"Analysis tests for artifact_type validation on oci_image"

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("@bazel_skylib//rules:write_file.bzl", "write_file")
load("//oci/private:image.bzl", "oci_image")

def _failure_test_impl(ctx):
    env = analysistest.begin(ctx)
    asserts.expect_failure(env, ctx.attr.expected_error)
    return analysistest.end(env)

artifact_type_failure_test = analysistest.make(
    _failure_test_impl,
    expect_failure = True,
    attrs = {
        "expected_error": attr.string(mandatory = True),
    },
)

def artifact_type_test_suite(name):
    """Test suite verifying analysis-time validation for artifact_type."""
    write_file(
        name = name + "_labels_file",
        out = name + ".labels.txt",
        content = ["foo=bar"],
        tags = ["manual"],
    )

    oci_image(
        name = name + "_empty_config_with_labels",
        artifact_type = "application/spdx+json",
        labels = ":" + name + "_labels_file",
        tags = ["manual"],
    )

    artifact_type_failure_test(
        name = name + "_rejects_labels_on_empty_config",
        target_under_test = ":" + name + "_empty_config_with_labels",
        expected_error = "'labels' cannot be set when 'artifact_type' is used without 'base' or 'os'/'architecture'",
    )

    oci_image(
        name = name + "_partial_platform",
        artifact_type = "application/spdx+json",
        os = "linux",
        tags = ["manual"],
    )

    artifact_type_failure_test(
        name = name + "_rejects_partial_platform",
        target_under_test = ":" + name + "_partial_platform",
        expected_error = "'os' and 'architecture' are mandatory when 'base' is unspecified.",
    )
