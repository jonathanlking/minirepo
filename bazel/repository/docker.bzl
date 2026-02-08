load("@rules_oci//oci:repositories.bzl", "LATEST_CRANE_VERSION", "oci_register_toolchains")

def setup_docker():
   oci_register_toolchains(
       name = "oci",
       crane_version = LATEST_CRANE_VERSION,
   )
