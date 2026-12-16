# Prefer a system libvips (apt/brew). On machines without sudo, a local
# dependency tree may be placed at /tmp/marmalade-libs/lib for development/test.
# LD_LIBRARY_PATH must be set before ruby-vips loads the shared library.
local_lib = "/tmp/marmalade-libs/lib"
if File.directory?(local_lib)
  ENV["LD_LIBRARY_PATH"] = [ local_lib, ENV["LD_LIBRARY_PATH"] ].compact.reject(&:empty?).join(":")
end
