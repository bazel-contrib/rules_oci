"Analysis test for the launcher of oci_push when the exec platform is Windows"

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _windows_push_test_impl(ctx):
    env = analysistest.begin(ctx)
    info = analysistest.target_under_test(env)[DefaultInfo]
    asserts.equals(env, "bat", info.files_to_run.executable.extension)

    # The launcher only finds the script, and Bazel only builds it, if it is in the runfiles.
    scripts = [file.basename for file in info.default_runfiles.files.to_list() if file.basename.startswith("push_")]
    asserts.true(env, "push_windows_push.sh" in scripts, "expected the push script in the runfiles, got: {}".format(scripts))
    return analysistest.end(env)

windows_push_test = analysistest.make(
    _windows_push_test_impl,
    config_settings = {
        "//command_line_option:extra_execution_platforms": str(Label("//oci/tests:windows_exec")),
    },
)
