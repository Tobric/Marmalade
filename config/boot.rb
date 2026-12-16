ENV["BUNDLE_GEMFILE"] ||= File.expand_path("../Gemfile", __dir__)

# Local libvips fallback (see config/initializers/libvips_path.rb). Set early so
# ImageProcessing/ruby-vips can resolve libvips.so when the OS package is absent.
local_lib = "/tmp/marmalade-libs/lib"
if File.directory?(local_lib)
  ENV["LD_LIBRARY_PATH"] = [ local_lib, ENV["LD_LIBRARY_PATH"] ].compact.reject(&:empty?).join(":")
end

require "bundler/setup" # Set up gems listed in the Gemfile.
require "bootsnap/setup" # Speed up boot time by caching expensive operations.
