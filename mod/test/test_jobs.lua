local helpers = require("test.helpers")
local invoke = helpers.invoke

describe("jobs", function()
  test("make, prepare and deploy a blueprint job", function()
    local made = invoke("make_blueprint", {name = "test", entities = {}})
    assert.are.equal(made.kind, "make_blueprint")
    local prepared = invoke("prepare_blueprint", {job_id = made.id})
    assert.are.equal(prepared.kind, "prepare_blueprint")
    local deployed = invoke("deploy_ghosts", {job_id = prepared.id})
    assert.are.equal(deployed.kind, "deploy_ghosts")
    local inspected = invoke("inspect_job", {job_id = deployed.id})
    assert.are.equal(inspected.id, deployed.id)
    assert.are.equal(inspected.kind, "deploy_ghosts")
  end)

  test("the 51st job evicts the first instead of hanging", function()
    local first = invoke("make_blueprint", {name = "evict", entities = {}})
    local last
    for _ = 1, 50 do
      last = invoke("make_blueprint", {name = "evict", entities = {}})
    end
    assert.are.equal(last.id, first.id + 50)
    assert.is_false(pcall(invoke, "inspect_job", {job_id = first.id}))
    assert.are.equal(invoke("inspect_job", {job_id = last.id}).id, last.id)
  end)

  test("factory_history lists jobs newest first", function()
    local result = invoke("factory_history", {limit = 5})
    assert.is_table(result.jobs)
    for i = 2, #result.jobs do
      assert.is_true(result.jobs[i].id < result.jobs[i - 1].id)
    end
  end)
end)
