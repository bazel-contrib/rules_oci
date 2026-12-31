"Analysis test for the command that builds an image when the exec platform is Windows"

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _windows_image_test_impl(ctx):
    env = analysistest.begin(ctx)
    argv = [
        action.argv
        for action in analysistest.target_actions(env)
        if action.mnemonic == "OCIImage"
    ][0]
    asserts.false(env, argv[0].endswith(".bat"), "expected the shell, got: " + argv[0])
    asserts.true(env, argv[1].endswith("/image_scratch_image.sh"), "expected the script, got: " + argv[1])
    return analysistest.end(env)

windows_image_test = analysistest.make(
    _windows_image_test_impl,
    config_settings = {
        "//command_line_option:extra_execution_platforms": str(Label("//oci/tests:windows_exec")),
    },
)
