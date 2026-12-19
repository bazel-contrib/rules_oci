"Analysis test that oci_image does not depend on symlinks when the exec platform is Windows"

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _windows_copy_test_impl(ctx):
    env = analysistest.begin(ctx)

    # An image is only complete without runfiles if it holds copies of its blobs.
    target = analysistest.target_under_test(env)
    runfiles = target[DefaultInfo].default_runfiles.files.to_list()
    asserts.equals(env, [], [f.short_path for f in runfiles])
    return analysistest.end(env)

windows_copy_test = analysistest.make(
    _windows_copy_test_impl,
    config_settings = {
        "//command_line_option:extra_execution_platforms": str(Label("//oci/tests:windows_exec")),
    },
)
