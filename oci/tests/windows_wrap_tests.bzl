"Analysis tests for the .bat wrappers created when the exec platform is Windows"

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _bat_writes(env):
    return {
        out.short_path: action
        for action in analysistest.target_actions(env)
        for out in action.outputs.to_list()
        if out.extension == "bat"
    }

def _windows_wrappers_test_impl(ctx):
    env = analysistest.begin(ctx)
    bats = _bat_writes(env)
    asserts.equals(env, ctx.attr.expected_wrappers, sorted(bats.keys()))
    for bat, launcher in ctx.attr.expected_launchers.items():
        if bat not in bats:
            continue
        command = '-c "{} !args!"'.format(launcher)
        asserts.true(
            env,
            command in bats[bat].content,
            "expected {} to run `{}`, got:\n{}".format(bat, command, bats[bat].content),
        )
    return analysistest.end(env)

windows_wrappers_test = analysistest.make(
    _windows_wrappers_test_impl,
    attrs = {
        "expected_launchers": attr.string_dict(
            doc = "The launcher each wrapper, by short path, passes to bash",
        ),
        "expected_wrappers": attr.string_list(),
    },
    config_settings = {
        "//command_line_option:extra_execution_platforms": str(Label("//oci/tests:windows_exec")),
    },
)
