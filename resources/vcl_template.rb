# frozen_string_literal: true

provides :vcl_template
unified_mode true

property :service_name, String, default: 'varnish', regex: VarnishCookbook::Helpers.service_name_pattern
property :notify_service, [true, false], default: true
property :vcl_name, String, name_property: true
property :source, String, default: lazy { "#{::File.basename(vcl_name)}.erb" }
property :cookbook, String
property :owner, String, default: 'root'
property :group, String, default: 'root'
property :mode, String, default: '0644'
property :variables, Hash, default: {}
property :varnish_dir, String, default: '/etc/varnish'
property :vcl_path, String, default: lazy { ::File.join(varnish_dir, vcl_name) }

default_action :configure

action :configure do
  extend VarnishCookbook::Helpers
  service new_resource.service_name do
    supports restart: true, reload: true
    action :nothing
  end

  begin
    installed_version = VarnishCookbook::Helpers.installed_major_version
  rescue
    installed_version = nil
    Chef::Log.warn 'varnish version will not be available in vcl_template variables.'
  end

  var_hash = new_resource.variables
  merged_var_hash = Chef::Mixin::DeepMerge.deep_merge(
    {
      varnish: {
        installed_version: installed_version,
      },
    }, var_hash
  )

  template new_resource.vcl_path do
    source new_resource.source
    cookbook new_resource.cookbook if new_resource.cookbook
    owner new_resource.owner
    group new_resource.group
    mode new_resource.mode
    variables merged_var_hash
    notifies :reload, "service[#{new_resource.service_name}]", :delayed if new_resource.notify_service
  end
end

action :unconfigure do
  service new_resource.service_name do
    supports restart: true, reload: true
    action :nothing
  end

  file new_resource.vcl_path do
    action :delete
    notifies :reload, "service[#{new_resource.service_name}]", :delayed if new_resource.notify_service
  end
end
