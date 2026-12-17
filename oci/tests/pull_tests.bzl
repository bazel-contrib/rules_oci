"Unit tests for oci_pull implementation"

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("//oci/private:authn.bzl", "authn")
load("//oci/private:util.bzl", "util")

def _parse_image_test_impl(ctx):
    env = unittest.begin(ctx)
    asserts.equals(
        env,
        ("https", "index.docker.io", "library/debian", None, None),
        util.parse_image("debian"),
    )
    asserts.equals(
        env,
        ("https", "index.docker.io", "library/debian", None, None),
        util.parse_image("docker.io/library/debian"),
    )
    asserts.equals(
        env,
        ("https", "index.docker.io", "library/debian", None, "latest"),
        util.parse_image("debian:latest"),
    )
    asserts.equals(
        env,
        ("https", "index.docker.io", "library/debian", "sha256:deadbeef", None),
        util.parse_image("debian@sha256:deadbeef"),
    )
    asserts.equals(
        env,
        ("https", "index.docker.io", "library/debian", None, None),
        util.parse_image("https://docker.io/library/debian"),
    )
    asserts.equals(
        env,
        ("http", "localhost:8080", "some/image", None, "stable"),
        util.parse_image("http://localhost:8080/some/image:stable"),
    )
    return unittest.end(env)

parse_image_test = unittest.make(_parse_image_test_impl)

def _parse_www_authenticate_test_impl(ctx):
    env = unittest.begin(ctx)
    asserts.equals(
        env,
        {
            "Bearer": {"realm": "https://auth.docker.io/token", "service": "registry.docker.io", "scope": "repository:library/ubuntu:pull"},
            "Bearer2": {"realm": "https://auth.docker.io/token", "service": "registry.docker.io", "scope": "repository:library/ubuntu:pull"},
        },
        util.parse_www_authenticate('''\
Bearer realm="https://auth.docker.io/token",service="registry.docker.io",scope="repository:library/ubuntu:pull" 
Bearer2 realm="https://auth.docker.io/token",service="registry.docker.io",scope="repository:library/ubuntu:pull"
'''),
    )
    asserts.equals(
        env,
        {"Bearer": {"realm": "https://auth.docker.io/token", "service": "registry.docker.io", "scope": "repository:library/ubuntu:pull"}},
        util.parse_www_authenticate('Bearer realm="https://auth.docker.io/token",service="registry.docker.io",scope="repository:library/ubuntu:pull"'),
    )
    return unittest.end(env)

parse_www_authenticate_test = unittest.make(_parse_www_authenticate_test_impl)

def _registry_credentials_test_impl(ctx):
    env = unittest.begin(ctx)
    credentials = {"username": "test-user", "password": "test-password"}
    basic = {"type": "basic", "login": "test-user", "password": "test-password"}

    for key, registry, scheme, expected in [
        ("registry.example", "registry.example", "https", basic),
        ("https://registry.example/v1/", "registry.example", "https", basic),
        ("https://registry.example/v1", "registry.example", "https", basic),
        ("https://registry.example/v2", "registry.example", "https", basic),
        ("registry.example/v2", "registry.example", "https", {}),
        ("https://registry.example/v2/", "registry.example", "https", basic),
        ("http://registry.example:5000/v2", "registry.example:5000", "https", basic),
        ("http://[::1]:5000/v2", "[::1]:5000", "http", basic),
        ("https://registry.example:5000/v2", "registry.example", "https", {}),
        ("https://registry.example:5000/v2", "registry.example:5001", "https", {}),
        ("https://other-registry.example/v2", "registry.example", "https", {}),
        ("https://registry.example/team/v2", "registry.example", "https", {}),
        ("https://registry.example/v2/team", "registry.example", "https", {}),
        ("https://user@registry.example/v2", "registry.example", "https", {}),
        ("https:///registry.example/v2", "registry.example", "https", {}),
        ("ftp://registry.example/v2", "registry.example", "https", {}),
        ("https://registry.example/v2?query", "registry.example", "https", {}),
        ("https://registry.example:5000/v2", "registry.example:5000", "https", basic),
        ("https://registry.example:5000/v2", "registry.example:5000", "http", {}),
        ("https://registry.example:5000/v2/", "registry.example:5000", "http", {}),
        ("http://registry.example:5000/v2/", "registry.example:5000", "http", basic),
        ("registry.example:5000", "registry.example:5000", "http", basic),
        ("https://registry.example:5000", "registry.example:5000", "http", basic),
        ("https://registry.example:5000/v1", "registry.example:5000", "http", {}),
        ("https://registry.example:5000/v1/", "registry.example:5000", "http", basic),
    ]:
        config = json.encode({"auths": {key: credentials}})
        rctx = struct(
            attr = struct(scheme = scheme, www_authenticate_challenges = {}),
            os = struct(environ = {}),
            read = lambda path, watch = "auto": config,
        )
        authenticator = authn.new(rctx, config_path = "config.json", reproducible = True)
        asserts.equals(env, expected, authenticator.get_token(registry, "test/image"), "{} for {}://{}".format(key, scheme, registry))

    return unittest.end(env)

registry_credentials_test = unittest.make(_registry_credentials_test_impl)
