"""GTK4 / Libadwaita floating widget UI for Melora Standalone."""

from pathlib import Path
import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import Adw, Gdk, GdkPixbuf, Gio, GLib, Gtk, Pango  # noqa: E402

from . import APP_ID, format_util, player as mpris, sync
from .config import Config, ViewState
from .service import MeloraService


class MeloraWindow(Adw.ApplicationWindow):
    def __init__(self, app: Adw.Application, service: MeloraService, cfg: Config, state: ViewState) -> None:
        super().__init__(application=app, title="Melora")
        self.service = service
        self.cfg = cfg
        self.state = state
        self._last_cover_path: str | None = "__unset__"
        self._last_lyrics_sig: str | None = None
        self._last_active_idx: int = -2
        self._last_layers_key: tuple | None = None
        self._seeking = False
        self._lyric_rows: list[Gtk.Button] = []

        self.set_default_size(460, 620)
        self.set_size_request(380, 480)
        self.add_css_class("melora-window")
        self.connect("close-request", self._on_close_request)

        self._font_provider = Gtk.CssProvider()
        display = Gdk.Display.get_default()
        if display is not None:
            Gtk.StyleContext.add_provider_for_display(
                display, self._font_provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION + 1
            )
        self._apply_lyric_font_size()

        key_ctrl = Gtk.EventControllerKey()
        key_ctrl.connect("key-pressed", self._on_key_pressed)
        self.add_controller(key_ctrl)

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        root.set_margin_bottom(14)
        self.set_content(root)

        # Header with drag handle + tab bar + hide button
        header = Adw.HeaderBar()
        header.set_show_start_title_buttons(False)
        header.set_show_end_title_buttons(False)
        header.add_css_class("flat")

        tab_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=4)
        tab_box.add_css_class("melora-tab-bar")
        self._tab_buttons: dict[str, Gtk.Button] = {}
        for tab_id, label in (("player", "Player"), ("lyrics", "Lyrics"), ("settings", "Settings")):
            btn = Gtk.Button(label=label)
            btn.add_css_class("melora-tab")
            btn.connect("clicked", lambda _b, t=tab_id: self._switch_tab(t))
            tab_box.append(btn)
            self._tab_buttons[tab_id] = btn
        header.set_title_widget(tab_box)

        hide_btn = Gtk.Button.new_from_icon_name("window-close-symbolic")
        hide_btn.add_css_class("flat")
        hide_btn.set_tooltip_text("Hide (Esc)")
        hide_btn.connect("clicked", lambda _b: self.set_visible(False))
        header.pack_end(hide_btn)
        root.append(header)

        # Main stack
        self.stack = Gtk.Stack()
        self.stack.set_transition_type(Gtk.StackTransitionType.CROSSFADE)
        self.stack.set_vexpand(True)
        root.append(self.stack)

        self.stack.add_named(self._build_player_page(), "player")
        self.stack.add_named(self._build_lyrics_page(), "lyrics")
        self.stack.add_named(self._build_settings_page(), "settings")

        self._switch_tab(self.state.active_tab, save=False)

        self.service.add_listener(lambda: GLib.idle_add(self._refresh_ui))
        GLib.idle_add(self._on_tick)
        GLib.timeout_add(250, self._on_tick)

    def _on_close_request(self, _win: Gtk.Window) -> bool:
        self.set_visible(False)
        return True

    def _on_key_pressed(self, _ctrl: Gtk.EventControllerKey, keyval: int, _keycode: int, _state: Gdk.ModifierType) -> bool:
        if keyval == Gdk.KEY_Escape:
            self.set_visible(False)
            return True
        if keyval == Gdk.KEY_space and self.state.active_tab != "settings":
            mpris.play_pause(self.service.player_filter)
            return True
        return False

    def _on_tick(self) -> bool:
        self.service.tick()
        return True

    def _switch_tab(self, tab_id: str, save: bool = True) -> None:
        self.state.active_tab = tab_id
        self.stack.set_visible_child_name(tab_id)
        for tid, btn in self._tab_buttons.items():
            if tid == tab_id:
                btn.add_css_class("active")
            else:
                btn.remove_css_class("active")
        if save:
            self.state.save()

    # ---------------- Player Page ----------------

    def _build_player_page(self) -> Gtk.Widget:
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        box.set_margin_start(18)
        box.set_margin_end(18)
        box.set_valign(Gtk.Align.CENTER)
        box.set_vexpand(True)

        # Cover art frame
        self.cover_frame = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.cover_frame.set_halign(Gtk.Align.CENTER)
        self.cover_frame.add_css_class("melora-cover-frame")
        self.cover_picture = Gtk.Picture()
        self.cover_picture.set_size_request(192, 192)
        self.cover_picture.set_content_fit(Gtk.ContentFit.COVER)
        self.cover_picture.set_can_shrink(True)

        self.cover_placeholder = Gtk.Box()
        self.cover_placeholder.add_css_class("melora-cover-empty")
        self.cover_placeholder.set_halign(Gtk.Align.CENTER)
        self.cover_placeholder.set_valign(Gtk.Align.CENTER)
        icon = Gtk.Image.new_from_icon_name("audio-x-generic-symbolic")
        icon.set_pixel_size(56)
        icon.set_hexpand(True)
        icon.set_vexpand(True)
        self.cover_placeholder.append(icon)

        self.cover_stack = Gtk.Stack()
        self.cover_stack.add_named(self.cover_placeholder, "empty")
        self.cover_stack.add_named(self.cover_picture, "img")
        self.cover_frame.append(self.cover_stack)
        box.append(self.cover_frame)

        # Track metadata
        self.title_label = Gtk.Label(label="Nothing is playing")
        self.title_label.add_css_class("melora-title")
        self.title_label.set_ellipsize(Pango.EllipsizeMode.END)
        self.title_label.set_max_width_chars(34)
        box.append(self.title_label)

        self.artist_label = Gtk.Label(label="Start a track in any MPRIS player")
        self.artist_label.add_css_class("melora-artist")
        self.artist_label.set_ellipsize(Pango.EllipsizeMode.END)
        self.artist_label.set_max_width_chars(40)
        box.append(self.artist_label)

        self.badge_label = Gtk.Label(label="Stopped")
        self.badge_label.add_css_class("melora-badge")
        self.badge_label.set_halign(Gtk.Align.CENTER)
        box.append(self.badge_label)

        # Live lyric preview card
        preview_card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        preview_card.add_css_class("melora-preview-card")
        self.preview_main = Gtk.Label(label="—")
        self.preview_main.add_css_class("melora-preview-main")
        self.preview_main.set_wrap(True)
        self.preview_main.set_justify(Gtk.Justification.CENTER)
        self.preview_sub = Gtk.Label(label="")
        self.preview_sub.add_css_class("melora-preview-sub")
        self.preview_sub.set_wrap(True)
        self.preview_sub.set_justify(Gtk.Justification.CENTER)
        preview_card.append(self.preview_main)
        preview_card.append(self.preview_sub)
        box.append(preview_card)

        # Progress bar
        prog_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        self.progress_scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0.0, 1.0, 0.5)
        self.progress_scale.set_draw_value(False)
        self.progress_scale.connect("change-value", self._on_seek_slider)
        prog_box.append(self.progress_scale)

        time_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL)
        self.pos_label = Gtk.Label(label="0:00")
        self.pos_label.add_css_class("melora-time")
        self.pos_label.set_hexpand(True)
        self.pos_label.set_halign(Gtk.Align.START)
        self.len_label = Gtk.Label(label="0:00")
        self.len_label.add_css_class("melora-time")
        self.len_label.set_halign(Gtk.Align.END)
        time_row.append(self.pos_label)
        time_row.append(self.len_label)
        prog_box.append(time_row)
        box.append(prog_box)

        # Controls
        ctrl_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=18)
        ctrl_row.set_halign(Gtk.Align.CENTER)
        prev_btn = Gtk.Button.new_from_icon_name("media-skip-backward-symbolic")
        prev_btn.add_css_class("melora-ctrl-btn")
        prev_btn.connect("clicked", lambda _b: mpris.previous_track(self.service.player_filter))

        self.play_btn = Gtk.Button.new_from_icon_name("media-playback-start-symbolic")
        self.play_btn.add_css_class("melora-play-btn")
        self.play_btn.connect("clicked", lambda _b: mpris.play_pause(self.service.player_filter))

        next_btn = Gtk.Button.new_from_icon_name("media-skip-forward-symbolic")
        next_btn.add_css_class("melora-ctrl-btn")
        next_btn.connect("clicked", lambda _b: mpris.next_track(self.service.player_filter))

        ctrl_row.append(prev_btn)
        ctrl_row.append(self.play_btn)
        ctrl_row.append(next_btn)
        box.append(ctrl_row)

        return box

    def _on_seek_slider(self, _scale: Gtk.Range, _scroll: Gtk.ScrollType, value: float) -> bool:
        if self.service.track.active and self.service.track.length_ms > 0:
            mpris.seek_seconds(max(0.0, value), self.service.player_filter)
        return False

    # ---------------- Lyrics Page ----------------

    def _build_lyrics_page(self) -> Gtk.Widget:
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        box.set_margin_start(14)
        box.set_margin_end(14)

        # Layer toggle chips
        chip_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        chip_row.set_halign(Gtk.Align.CENTER)
        self._chip_orig = self._make_chip("Original", self.state.show_original, self._toggle_orig)
        self._chip_romaji = self._make_chip("Romaji", self.state.show_romaji, self._toggle_romaji)
        self._chip_tr = self._make_chip("Translation", self.state.show_translation, self._toggle_tr)
        chip_row.append(self._chip_orig)
        chip_row.append(self._chip_romaji)
        chip_row.append(self._chip_tr)
        box.append(chip_row)

        self.lyrics_status_label = Gtk.Label(label="Waiting for playback...")
        self.lyrics_status_label.add_css_class("melora-artist")
        self.lyrics_status_label.set_halign(Gtk.Align.CENTER)
        box.append(self.lyrics_status_label)

        self.lyrics_scroll = Gtk.ScrolledWindow()
        self.lyrics_scroll.set_vexpand(True)
        self.lyrics_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.lyrics_list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.lyrics_scroll.set_child(self.lyrics_list_box)
        box.append(self.lyrics_scroll)

        # Mini-player bar
        mini = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        mini.add_css_class("melora-mini-bar")
        self.mini_title = Gtk.Label(label="Nothing playing")
        self.mini_title.set_hexpand(True)
        self.mini_title.set_halign(Gtk.Align.START)
        self.mini_title.set_ellipsize(Pango.EllipsizeMode.END)
        mini.append(self.mini_title)

        m_prev = Gtk.Button.new_from_icon_name("media-skip-backward-symbolic")
        m_prev.add_css_class("flat")
        m_prev.connect("clicked", lambda _b: mpris.previous_track(self.service.player_filter))
        self.mini_play = Gtk.Button.new_from_icon_name("media-playback-start-symbolic")
        self.mini_play.add_css_class("flat")
        self.mini_play.connect("clicked", lambda _b: mpris.play_pause(self.service.player_filter))
        m_next = Gtk.Button.new_from_icon_name("media-skip-forward-symbolic")
        m_next.add_css_class("flat")
        m_next.connect("clicked", lambda _b: mpris.next_track(self.service.player_filter))
        mini.append(m_prev)
        mini.append(self.mini_play)
        mini.append(m_next)
        box.append(mini)
        return box

    def _make_chip(self, label: str, active: bool, cb) -> Gtk.Button:
        btn = Gtk.Button(label=label)
        btn.add_css_class("melora-chip")
        if active:
            btn.add_css_class("active")
        btn.connect("clicked", cb)
        return btn

    def _sync_chip_styles(self) -> None:
        for btn, on in (
            (self._chip_orig, self.state.show_original),
            (self._chip_romaji, self.state.show_romaji),
            (self._chip_tr, self.state.show_translation),
        ):
            if on:
                btn.add_css_class("active")
            else:
                btn.remove_css_class("active")

    def _toggle_orig(self, _b: Gtk.Button) -> None:
        self.state.show_original = not self.state.show_original
        self.state.save()
        self._sync_chip_styles()
        self._last_layers_key = None
        self._refresh_ui()

    def _toggle_romaji(self, _b: Gtk.Button) -> None:
        self.state.show_romaji = not self.state.show_romaji
        self.state.save()
        self._sync_chip_styles()
        self._last_layers_key = None
        self._refresh_ui()

    def _toggle_tr(self, _b: Gtk.Button) -> None:
        self.state.show_translation = not self.state.show_translation
        self.state.save()
        self._sync_chip_styles()
        self._last_layers_key = None
        self._refresh_ui()

    # ---------------- Settings Page ----------------

    def _build_settings_page(self) -> Gtk.Widget:
        scroll = Gtk.ScrolledWindow()
        scroll.set_vexpand(True)
        group = Adw.PreferencesGroup(title="Melora Settings")
        group.set_margin_start(14)
        group.set_margin_end(14)
        group.set_margin_top(8)

        # Lyric offset
        offset_row = Adw.SpinRow.new_with_range(-5000, 5000, 50)
        offset_row.set_title("Lyric timing offset (ms)")
        offset_row.set_subtitle("Positive values make lyrics appear earlier")
        offset_row.set_value(self.cfg.lyric_offset_ms)
        offset_row.connect("notify::value", self._on_offset_changed)
        group.add(offset_row)

        # Font size
        font_row = Adw.SpinRow.new_with_range(14, 36, 1)
        font_row.set_title("Active lyric font size")
        font_row.set_value(self.cfg.lyric_font_size)
        font_row.connect("notify::value", self._on_font_changed)
        group.add(font_row)

        # Preferred language
        lang_model = Gtk.StringList.new(["Indonesian (id)", "English (en)"])
        lang_row = Adw.ComboRow(title="Preferred translation language", model=lang_model)
        lang_row.set_selected(0 if self.cfg.preferred_language == "id" else 1)
        lang_row.connect("notify::selected", self._on_lang_changed)
        group.add(lang_row)

        # Show cover
        cover_row = Adw.SwitchRow(title="Show album cover")
        cover_row.set_active(self.cfg.show_cover)
        cover_row.connect("notify::active", self._on_cover_toggled)
        group.add(cover_row)

        # Lyric source
        src_model = Gtk.StringList.new([
            "Local .lrc first, then LRCLIB",
            "LRCLIB only",
            "Local .lrc only",
        ])
        src_map = ["local_then_lrclib", "lrclib_only", "local_only"]
        src_row = Adw.ComboRow(title="Lyric source", model=src_model)
        src_row.set_selected(src_map.index(self.cfg.lyric_source))
        src_row.connect("notify::selected", self._on_source_changed)
        group.add(src_row)

        scroll.set_child(group)
        return scroll

    def _on_offset_changed(self, row: Adw.SpinRow, _p) -> None:
        self.cfg.lyric_offset_ms = int(row.get_value())
        self.cfg.save()
        self.service.reload_config(self.cfg)

    def _apply_lyric_font_size(self) -> None:
        css = f".melora-lyric-row.active .melora-lyric-text {{ font-size: {self.cfg.lyric_font_size}px; }}"
        self._font_provider.load_from_string(css)

    def _on_font_changed(self, row: Adw.SpinRow, _p) -> None:
        self.cfg.lyric_font_size = int(row.get_value())
        self.cfg.save()
        self._apply_lyric_font_size()
        self._last_layers_key = None
        self._refresh_ui()

    def _on_lang_changed(self, row: Adw.ComboRow, _p) -> None:
        self.cfg.preferred_language = "id" if row.get_selected() == 0 else "en"
        self.cfg.save()
        self.service.reload_config(self.cfg)
        self._last_layers_key = None
        self._refresh_ui()

    def _on_cover_toggled(self, row: Adw.SwitchRow, _p) -> None:
        self.cfg.show_cover = row.get_active()
        self.cfg.save()
        self.cover_frame.set_visible(self.cfg.show_cover)

    def _on_source_changed(self, row: Adw.ComboRow, _p) -> None:
        src_map = ["local_then_lrclib", "lrclib_only", "local_only"]
        self.cfg.lyric_source = src_map[row.get_selected()]
        self.cfg.save()
        self.service.reload_config(self.cfg)

    # ---------------- UI Refresh ----------------

    def _refresh_ui(self) -> bool:
        track = self.service.track
        lyrics = self.service.lyrics
        cover_path = self.service.cover_path

        self.cover_frame.set_visible(self.cfg.show_cover)
        if cover_path != self._last_cover_path:
            self._last_cover_path = cover_path
            if cover_path and Path(cover_path).is_file():
                try:
                    pixbuf = GdkPixbuf.Pixbuf.new_from_file_at_scale(cover_path, 384, 384, True)
                    tex = Gdk.Texture.new_for_pixbuf(pixbuf)
                    self.cover_picture.set_paintable(tex)
                    self.cover_stack.set_visible_child_name("img")
                except GLib.Error:
                    self.cover_stack.set_visible_child_name("empty")
            else:
                self.cover_stack.set_visible_child_name("empty")

        if not track.active:
            self.title_label.set_text("Nothing is playing")
            self.artist_label.set_text("Start a track in any MPRIS player")
            self.badge_label.set_text("Stopped")
            self.badge_label.add_css_class("paused")
            self.mini_title.set_text("Nothing playing")
            self.pos_label.set_text("0:00")
            self.len_label.set_text("0:00")
            self.progress_scale.set_value(0.0)
            self.play_btn.set_icon_name("media-playback-start-symbolic")
            self.mini_play.set_icon_name("media-playback-start-symbolic")
            self.preview_main.set_text("—")
            self.preview_sub.set_text("")
        else:
            self.title_label.set_text(track.title)
            artist_line = track.artist or "Unknown artist"
            if track.album:
                artist_line = f"{artist_line} • {track.album}"
            self.artist_label.set_text(artist_line)
            self.mini_title.set_text(f"{track.artist} - {track.title}" if track.artist else track.title)

            p_clean = format_util.clean_player_name(track.player_name)
            self.badge_label.set_text(f"{p_clean} • {track.status}")
            if track.status == "Playing":
                self.badge_label.remove_css_class("paused")
                self.play_btn.set_icon_name("media-playback-pause-symbolic")
                self.mini_play.set_icon_name("media-playback-pause-symbolic")
            else:
                self.badge_label.add_css_class("paused")
                self.play_btn.set_icon_name("media-playback-start-symbolic")
                self.mini_play.set_icon_name("media-playback-start-symbolic")

            len_sec = max(1.0, track.length_ms / 1000.0)
            pos_sec = min(len_sec, track.position_ms / 1000.0)
            self.progress_scale.set_range(0.0, len_sec)
            self.progress_scale.set_value(pos_sec)
            self.pos_label.set_text(format_util.format_ms(track.position_ms))
            self.len_label.set_text(format_util.format_ms(track.length_ms))

        # Active lyric index & preview
        active_idx = -1
        if lyrics.status == "found" and lyrics.synced and lyrics.lines:
            active_idx, _ = sync.at(lyrics.lines, track.position_ms, self.cfg.lyric_offset_ms, track.length_ms)

        self._update_preview(lyrics, active_idx)
        self._update_lyrics_list(lyrics, active_idx)
        return False

    def _update_preview(self, lyrics, active_idx: int) -> None:
        if lyrics.status == "loading":
            self.preview_main.set_text("Searching lyrics...")
            self.preview_sub.set_text("")
        elif lyrics.status == "found" and lyrics.instrumental:
            self.preview_main.set_text("Instrumental track")
            self.preview_sub.set_text("")
        elif lyrics.status == "found" and lyrics.synced and 0 <= active_idx < len(lyrics.lines):
            self.preview_main.set_text(lyrics.lines[active_idx].text or "♪")
            sub = ""
            tr_list = lyrics.translations.get(self.cfg.preferred_language)
            if self.state.show_translation and tr_list and active_idx < len(tr_list) and tr_list[active_idx]:
                sub = tr_list[active_idx]
            elif self.state.show_romaji and lyrics.romaji and active_idx < len(lyrics.romaji) and lyrics.romaji[active_idx]:
                sub = lyrics.romaji[active_idx]
            self.preview_sub.set_text(sub)
        elif lyrics.status == "found" and not lyrics.synced:
            self.preview_main.set_text("Unsynced lyrics available")
            self.preview_sub.set_text("Open Lyrics tab to read")
        elif lyrics.status == "notfound":
            self.preview_main.set_text("No lyrics found")
            self.preview_sub.set_text("")
        else:
            self.preview_main.set_text("—")
            self.preview_sub.set_text("")

    def _update_lyrics_list(self, lyrics, active_idx: int) -> None:
        tr_list = lyrics.translations.get(self.cfg.preferred_language)
        layers_key = (
            lyrics.sig,
            lyrics.status,
            len(lyrics.lines),
            len(lyrics.romaji),
            len(tr_list) if tr_list else 0,
            self.state.show_original,
            self.state.show_romaji,
            self.state.show_translation,
            self.cfg.lyric_font_size,
        )

        if layers_key != self._last_layers_key:
            self._last_layers_key = layers_key
            self._last_active_idx = -2
            while child := self.lyrics_list_box.get_first_child():
                self.lyrics_list_box.remove(child)
            self._lyric_rows.clear()

            if lyrics.status == "loading":
                self.lyrics_status_label.set_text("Searching lyrics...")
            elif lyrics.status == "notfound":
                self.lyrics_status_label.set_text("No lyrics found for this track.")
            elif lyrics.status == "found" and lyrics.instrumental:
                self.lyrics_status_label.set_text("Instrumental track.")
            elif lyrics.status == "found" and lyrics.lines:
                kind = "Synced" if lyrics.synced else "Plain"
                self.lyrics_status_label.set_text(f"{kind} lyrics • {lyrics.source}")
                for idx, line in enumerate(lyrics.lines):
                    row_btn = Gtk.Button()
                    row_btn.add_css_class("melora-lyric-row")
                    vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
                    if self.state.show_original:
                        lbl = Gtk.Label(label=line.text or "♪")
                        lbl.add_css_class("melora-lyric-text")
                        lbl.set_wrap(True)
                        lbl.set_xalign(0.0)
                        vbox.append(lbl)
                    if self.state.show_romaji and idx < len(lyrics.romaji) and lyrics.romaji[idx]:
                        rlbl = Gtk.Label(label=lyrics.romaji[idx])
                        rlbl.add_css_class("melora-lyric-sub")
                        rlbl.set_wrap(True)
                        rlbl.set_xalign(0.0)
                        vbox.append(rlbl)
                    if self.state.show_translation and tr_list and idx < len(tr_list) and tr_list[idx]:
                        tlbl = Gtk.Label(label=tr_list[idx])
                        tlbl.add_css_class("melora-lyric-sub")
                        tlbl.set_wrap(True)
                        tlbl.set_xalign(0.0)
                        vbox.append(tlbl)

                    row_btn.set_child(vbox)
                    if line.t is not None:
                        t_sec = line.t / 1000.0
                        row_btn.connect("clicked", lambda _b, s=t_sec: mpris.seek_seconds(s, self.service.player_filter))
                    self.lyrics_list_box.append(row_btn)
                    self._lyric_rows.append(row_btn)
            else:
                self.lyrics_status_label.set_text("Waiting for playback...")

        if active_idx != self._last_active_idx:
            if 0 <= self._last_active_idx < len(self._lyric_rows):
                self._lyric_rows[self._last_active_idx].remove_css_class("active")
            if 0 <= active_idx < len(self._lyric_rows):
                row = self._lyric_rows[active_idx]
                row.add_css_class("active")
                self._scroll_to_row(row)
            self._last_active_idx = active_idx

    def _scroll_to_row(self, row: Gtk.Widget) -> None:
        vadj = self.lyrics_scroll.get_vadjustment()
        alloc = row.get_allocation()
        if alloc.height <= 0:
            return
        page = vadj.get_page_size()
        target = max(0.0, alloc.y - (page / 2.0) + (alloc.height / 2.0))
        vadj.set_value(min(target, max(0.0, vadj.get_upper() - page)))


class MeloraApp(Adw.Application):
    def __init__(self, player_filter: str | None = None) -> None:
        super().__init__(
            application_id=APP_ID,
            flags=Gio.ApplicationFlags.HANDLES_COMMAND_LINE,
        )
        self.player_filter = player_filter
        self.window: MeloraWindow | None = None
        self._css_loaded = False

    def _ensure_css(self) -> None:
        if self._css_loaded:
            return
        provider = Gtk.CssProvider()
        css_path = Path(__file__).with_name("style.css")
        provider.load_from_path(str(css_path))
        display = Gdk.Display.get_default()
        if display is not None:
            Gtk.StyleContext.add_provider_for_display(
                display, provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            )
        self._css_loaded = True

    def _ensure_window(self) -> MeloraWindow:
        self._ensure_css()
        if self.window is None:
            cfg = Config.load()
            state = ViewState.load()
            service = MeloraService(cfg, self.player_filter)
            self.window = MeloraWindow(self, service, cfg, state)
        return self.window

    def do_activate(self) -> None:
        win = self._ensure_window()
        win.present()

    def do_command_line(self, command_line: Gio.ApplicationCommandLine) -> int:
        args = command_line.get_arguments()[1:]
        if "--quit" in args:
            self.quit()
            return 0

        for i, arg in enumerate(args):
            if arg == "--player" and i + 1 < len(args):
                self.player_filter = args[i + 1]

        win = self._ensure_window()
        if "--toggle" in args:
            if win.is_visible():
                win.set_visible(False)
            else:
                win.present()
        else:
            win.present()
        return 0


def run(argv: list[str]) -> int:
    app = MeloraApp()
    return app.run(argv)
