-- Minimal assertion helper for the Luau CLI.
local M = { passed = 0, failed = 0 }

local function report(ok, name, detail)
  if ok then
    M.passed += 1
  else
    M.failed += 1
    print("FAIL: " .. name .. " -> " .. detail)
  end
end

function M.eq(actual, expected, name)
  report(actual == expected, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

function M.near(actual, expected, name)
  local ok = type(actual) == "number" and math.abs(actual - expected) < 1e-9
  report(ok, name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

function M.finish()
  print(string.format("%d passed, %d failed", M.passed, M.failed))
  if M.failed > 0 then
    error("tests failed", 0)
  end
end

return M
