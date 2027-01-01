local locale = require("lib.locale")

-- The harness captures log() lines as "Log messages" in the test
-- report, so this test's log line shows the resolved text: if the
-- key is missing it prints Unknown key instead of the real string.
describe("locale resolution", function()
  test("locale.t resolves against strings.cfg", function()
    log(locale.t("automatron-title"))
    assert.are.equal(locale.t("automatron-title")[1], "automatron-mcp.automatron-title")
    assert.are.equal(locale.t("automatron-preset-detail", 2, 640, 384)[2], 2)
  end)
end)
