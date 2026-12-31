"Analysis test that oci_image does not depend on symlinks when the exec platform is Windows"

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _windows_copy_test_impl(ctx):
    env = analysistest.begin(ctx)

    # An image is only complete without runfiles if it holds copies of its blobs.
    target = analysistest.target_under_test(env)
    runfiles = target[DefaultInfo].default_runfiles.files.to_list()
    asserts.equals(env, [], [f.short_path for f in runfiles])

    # The base may have symlinks to its blobs, so the action needs its runfiles.
    actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "OCIImage"]
    asserts.equals(env, 1, len(actions))
    inputs = [f.short_path for f in actions[0].inputs.to_list()]
    asserts.true(env, "oci/tests/windows_copy_tests.bzl" in inputs, "the runfiles of the base are not inputs")
    return analysistest.end(env)

windows_copy_test = analysistest.make(
    _windows_copy_test_impl,
    config_settings = {
        "//command_line_option:extra_execution_platforms": str(Label("//oci/tests:windows_exec")),
    },
)
