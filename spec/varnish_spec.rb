# frozen_string_literal: true

require_relative 'spec_helper'

describe 'varnish' do
  step_into :varnish
  platform 'ubuntu', '24.04'

  before do
    stub_resources(6.0)
  end

  context 'with default properties' do
    recipe do
      varnish 'default' do
        ncsa_action :configure
      end
    end

    it { is_expected.to configure_varnish_repo('configure') }
    it { is_expected.to install_package('varnish') }
    it { is_expected.to configure_varnish_config('default') }
    it { is_expected.to configure_vcl_template('default.vcl') }
    it { is_expected.to enable_service('varnish') }
    it { is_expected.to start_service('varnish') }
    it { is_expected.to configure_varnish_log('default') }
    it { is_expected.to configure_varnish_log('default_ncsa') }
  end

  context 'with a custom service mask' do
    recipe do
      varnish 'default' do
        service_umask '027'
      end
    end

    it { is_expected.to configure_varnish_config('default').with(service_umask: '027') }
  end

  context 'with distro packages' do
    recipe do
      varnish 'default' do
        repo_action :nothing
        ncsa_action :configure
      end
    end

    it { is_expected.to_not configure_varnish_repo('configure') }
    it { is_expected.to install_package('varnish') }
    it { is_expected.to_not create_yum_epel('default') }

    context 'on AlmaLinux' do
      platform 'almalinux', '8'

      it { is_expected.to create_yum_epel('default') }
      it { is_expected.to install_package('varnish') }
    end
  end

  context 'with remove action' do
    recipe do
      varnish 'default' do
        action :remove
      end
    end

    it { is_expected.to unconfigure_varnish_log('default_ncsa') }
    it { is_expected.to unconfigure_varnish_log('default') }
    it { is_expected.to stop_service('varnish') }
    it { is_expected.to disable_service('varnish') }
    it { is_expected.to unconfigure_vcl_template('default.vcl') }
    it { is_expected.to unconfigure_varnish_config('default') }
    it { is_expected.to remove_package('varnish') }
    it { is_expected.to unconfigure_varnish_repo('configure') }
  end

  context 'with a custom service name' do
    recipe do
      varnish 'default' do
        service_name 'edge'
        ncsa_action :configure
      end
    end

    it { is_expected.to configure_varnish_config('default').with(service_name: 'edge') }
    it { is_expected.to configure_vcl_template('default.vcl').with(service_name: 'edge') }
    it { is_expected.to configure_varnish_log('default').with(service_name: 'edge') }
    it { is_expected.to configure_varnish_log('default_ncsa').with(service_name: 'edge') }
    it { is_expected.to start_service('edge') }
  end

  context 'when removing a custom service' do
    recipe do
      varnish 'default' do
        service_name 'edge'
        action :remove
      end
    end

    it { is_expected.to stop_service('edge') }
    it { is_expected.to disable_service('edge') }
    it { is_expected.to unconfigure_varnish_config('default').with(service_name: 'edge', notify_service: false) }
    it { is_expected.to unconfigure_vcl_template('default.vcl').with(service_name: 'edge', notify_service: false) }
  end
end
