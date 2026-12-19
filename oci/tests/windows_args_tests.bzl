"Analysis test for the arguments that the .bat wrapper passes on when the exec platform is Windows"

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _windows_args_test_impl(ctx):
    env = analysistest.begin(ctx)
    bats = [
        action.content
        for action in analysistest.target_actions(env)
        for out in action.outputs.to_list()
        if out.extension == "bat"
    ]
    asserts.equals(env, 1, len(bats))

    # Bazel has already quoted the arguments, so the wrapper must not escape them again.
    command = bats[0].splitlines()[-1]
    asserts.true(env, command.endswith('.sh" %*'), "expected unchanged arguments, got: " + command)
    return analysistest.end(env)

windows_args_test = analysistest.make(
    _windows_args_test_impl,
    config_settings = {
        "//command_line_option:extra_execution_platforms": str(Label("//oci/tests:windows_exec")),
    },
)
