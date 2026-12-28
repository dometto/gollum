# run this script with: rv run bundle exec ruby build_wasm.rb --clean

require "bundler/setup"
require "ruby_wasm"
require "ruby_wasm/cli"

# Remove host-specific build flags that can leak into WASI builds.
%w[
  CPPFLAGS
  CFLAGS
  CXXFLAGS
  LDFLAGS
  LIBRARY_PATH
  LD_LIBRARY_PATH
  DYLD_LIBRARY_PATH
  PKG_CONFIG_PATH
  PKG_CONFIG_LIBDIR
  PKG_CONFIG_SYSROOT_DIR
  CPATH
  C_INCLUDE_PATH
  CPLUS_INCLUDE_PATH
].each do |key|
  ENV.delete(key)
end

ENV["PKG_CONFIG_LIBDIR"] = ""
ENV["BUNDLE_GEMFILE"] = "Gemfile.wasm"
ENV["BUNDLE_PATH"] = "vendor/wasm"
ENV["BUNDLE_WITHOUT"] = "development:test"

module RubyWasm
  class CrossRubyProduct
    alias_method :configure_without_wasi_pkgconfig, :configure

    def configure(executor, reconfigure: false)
      pkg_config_dirs = [@libyaml, @zlib, @openssl]
        .compact
        .map { |dependency|
          File.join(dependency.install_root, "lib", "pkgconfig")
        }
        .select { |path| Dir.exist?(path) }

      ENV["PKG_CONFIG_LIBDIR"] = pkg_config_dirs.join(File::PATH_SEPARATOR)
      ENV["PKG_CONFIG_PATH"] = ""

      configure_without_wasi_pkgconfig(executor, reconfigure: reconfigure)
    end
  end
end

# Use versions of this gem that are compiled into Ruby, not the gems from the lockfile
RubyWasm::Packager::EXCLUDED_GEMS.concat(%w[json psych date stringio rdoc])

puts "Excluded gems: #{RubyWasm::Packager::EXCLUDED_GEMS.inspect}"

RubyWasm::CLI.new(stdout: $stdout, stderr: $stderr)
  .run(%w[build --ruby-version 4.0 -o gollum.wasm] + ARGV)
