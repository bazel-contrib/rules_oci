"Analysis tests for the .bat wrappers when the sh toolchain names its shell as a file"

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _shell_file_toolchain_impl(ctx):
    return [platform_common.ToolchainInfo(
        path = "",
        shell = ctx.file.shell,
        shell_runfiles = ctx.runfiles(ctx.files.shell),
    )]

# Mirrors an sh_toolchain that names its shell as a file target instead of an absolute path,
# see bazel-contrib/rules_shell#83.
shell_file_toolchain = rule(
    implementation = _shell_file_toolchain_impl,
    attrs = {
        "shell": attr.label(allow_single_file = True, mandatory = True),
    },
)

def _windows_shell_test_impl(ctx):
    env = analysistest.begin(ctx)

    # The test runs in its own configuration, so match the shell by short path.
    shell = ctx.file.shell.short_path
    actions = analysistest.target_actions(env)
    bats = [
        action
        for action in actions
        for out in action.outputs.to_list()
        if out.extension == "bat"
    ]
    asserts.true(env, len(bats) > 0, "expected a .bat wrapper")
    for bat in bats:
        asserts.false(env, '"" -c' in bat.content, "expected a bash path, got:\n" + bat.content)
        asserts.true(
            env,
            "/bin/{}\" -c".format(shell) in bat.content,
            "expected the wrapper to run {}, got:\n{}".format(shell, bat.content),
        )

    for action in actions:
        if action.argv and action.argv[0].endswith(".bat"):
            asserts.true(
                env,
                shell in [f.short_path for f in action.inputs.to_list()],
                "expected {} in the inputs of {}".format(shell, action.mnemonic),
            )

    if ctx.attr.expect_runfiles:
        target = analysistest.target_under_test(env)
        asserts.true(
            env,
            shell in [f.short_path for f in target[DefaultInfo].default_runfiles.files.to_list()],
            "expected {} in the runfiles".format(shell),
        )
    return analysistest.end(env)

def _image_layout_impl(ctx):
    layout = ctx.actions.declare_directory(ctx.label.name)
    ctx.actions.run_shell(outputs = [layout], command = "mkdir -p " + layout.path)
    return [DefaultInfo(files = depset([layout]))]

# A stand-in for an oci_image layout directory: the tests only analyze the wrappers.
image_layout = rule(implementation = _image_layout_impl)

windows_shell_test = analysistest.make(
    _windows_shell_test_impl,
    attrs = {
        "expect_runfiles": attr.bool(doc = "Whether the target runs the wrapper, so its runfiles need the shell"),
        "shell": attr.label(allow_single_file = True, mandatory = True),
    },
    config_settings = {
        "//command_line_option:extra_execution_platforms": str(Label("//oci/tests:windows_exec")),
        "//command_line_option:extra_toolchains": str(Label("//oci/tests:shell_file_toolchain")),
    },
)
