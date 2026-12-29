# Verifying artifacts with BloodVessel

Example: independently verify an OCI layout/artifact with [BloodVessel](https://github.com/z99wE/BloodVessel) (SHA-256 digest + size; MIT; npm: bloodvessel).

```sh
bloodvessel digest out.tar
bloodvessel verify out.tar sha256:<64-hex> <size>
```
