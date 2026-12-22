# frozen_string_literal: true

provides :varnish_config
unified_mode true

property :service_name, String, default: 'varnish', regex: VarnishCookbook::Helpers.service_name_pattern
property :notify_service, [true, false], default: true
property :conf_source, String, default: 'default_systemd.erb'
property :conf_cookbook, String, default: 'varnish'
property :conf_path, String, default: lazy { "/etc/systemd/system/#{VarnishCookbook::Helpers.service_unit_name(service_name)}" }

# Service config options
property :start_on_boot, [true, false],
          default: true,
          deprecated: 'This property has been deprecated and will be removed in a future release'
property :max_open_files, Integer, default: 131_072
property :max_locked_memory, Integer, default: 82_000
property :instance_name, String, default: lazy { VarnishCookbook::Helpers.hostname }
property :major_version, Float,
          equal_to: VarnishCookbook::Helpers.supported_versions,
          default: lazy { VarnishCookbook::Helpers.installed_major_version }

# Daemon options
property :listen_address, String, default: '0.0.0.0'
property :listen_port, Integer, default: 6081
property :secondary_listen_address, [String, nil]
property :secondary_listen_port, [Integer, nil]
property :path_to_vcl, String, default: '/etc/varnish/default.vcl'
property :admin_listen_bindings, Array, default: [], callbacks: {
  'must contain host:port or [IPv6]:port bindings' => lambda do |bindings|
    bindings.all? do |binding|
      next false unless binding.is_a?(String)

      match = /\A(?:[a-zA-Z0-9_.-]+|\[[a-fA-F0-9.]*:[a-fA-F0-9:.]+\]):([0-9]{1,5})\z/.match(binding)
      match && match[1].to_i.between?(1, 65_535)
    end
  end,
}
property :admin_listen_address, String, default: '127.0.0.1'
property :admin_listen_port, Integer, default: 6082
property :user, String,
          default: 'varnish',
          deprecated: 'This property has been deprecated and will be removed in a future release'
property :group, String,
          default: 'varnish',
          deprecated: 'This property has been deprecated and will be removed in a future release'
property :ccgroup, [String, nil],
          deprecated: 'This property has been deprecated and will be removed in a future release'
property :ttl, Integer,
          default: 120,
          deprecated: 'This property has been deprecated and will be removed in a future release'
property :storage, String, default: 'file', equal_to: %w(file malloc)
property :file_storage_path, String, default: '/var/lib/varnish/%s_storage.bin'
property :file_storage_size, String, default: '1GB'
property :malloc_percent, [Integer, nil], default: 33
property :malloc_size, [String, nil]
property :service_umask, String, regex: /\A0?[0-7]{3}\z/
property :parameters, Hash, default:
    {
      'thread_pools' => '4',
      'thread_pool_min' => '5',
      'thread_pool_max' => '500',
      'thread_pool_timeout' => '300',
    }
property :path_to_secret, String, default: '/etc/varnish/secret'
property :reload_cmd, [String, nil]

default_action :configure

action :configure do
  extend VarnishCookbook::Helpers
  if new_resource.admin_listen_bindings.length > 1 && VarnishCookbook::Helpers.installed_major_version < 7.1
    raise Chef::Exceptions::ValidationFailed, 'Multiple admin listeners require Varnish 7.1 or later'
  end

  systemd_daemon_reload

  malloc_default = percent_of_total_mem(node['memory']['total'], new_resource.malloc_percent)
  reload_command = new_resource.reload_cmd || default_reload_cmd(new_resource.major_version)

  service new_resource.service_name do
    supports restart: true, reload: true if new_resource.major_version < 5

    # https://github.com/varnishcache/varnish-cache/issues/2316
    supports restart: false, reload: true if new_resource.major_version >= 5

    action :nothing
  end

  template '/etc/varnish/varnish.params' do
    action :create
    variables(
      major_version: new_resource.major_version,
      malloc_size: new_resource.malloc_size || malloc_default,
      config: new_resource,
      reload_cmd: reload_command
    )
    cookbook 'varnish'
    notifies :restart, "service[#{new_resource.service_name}]", :delayed if new_resource.notify_service
  end

  # The reload-vcl script doesn't support the -j option in 4.1 and breaks reload on ubuntu.
  # This is fixed upstream but could cause issues if you are using the distro package.
  cookbook_file '/usr/share/varnish/reload-vcl' do
    extend VarnishCookbook::Helpers
    source 'reload-vcl'
    cookbook 'varnish'
    mode '0755'
    only_if { platform_family?('debian') }
  end

  execute 'generate secret file' do
    command "dd if=/dev/random of=#{new_resource.path_to_secret} count=1"
    creates new_resource.path_to_secret
    only_if { new_resource.major_version >= 6.1 }
  end

  template new_resource.conf_path do
    path new_resource.conf_path
    source new_resource.conf_source
    cookbook new_resource.conf_cookbook
    owner 'root'
    group 'root'
    mode '0644'
    variables(
      major_version: new_resource.major_version,
      malloc_size: new_resource.malloc_size || malloc_default,
      config: new_resource,
      reload_cmd: reload_command
    )
    notifies :restart, "service[#{new_resource.service_name}]", :delayed if new_resource.notify_service
    notifies :run, 'execute[systemctl-daemon-reload]', :immediately
  end
end

action :unconfigure do
  extend VarnishCookbook::Helpers
  systemd_daemon_reload

  service new_resource.service_name do
    action :nothing
  end

  file '/etc/varnish/varnish.params' do
    action :delete
    notifies :restart, "service[#{new_resource.service_name}]", :delayed if new_resource.notify_service
  end

  file '/usr/share/varnish/reload-vcl' do
    action :delete
    only_if { platform_family?('debian') }
  end

  file new_resource.path_to_secret do
    action :delete
    only_if { new_resource.major_version >= 6.1 }
  end

  file new_resource.conf_path do
    action :delete
    notifies :run, 'execute[systemctl-daemon-reload]', :immediately
  end
end
