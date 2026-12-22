# frozen_string_literal: true

require_relative 'spec_helper'

describe 'vcl_file' do
  step_into :vcl_file
  platform 'ubuntu', '24.04'

  context 'configure action' do
    recipe do
      vcl_file 'default.vcl' do
        service_name 'edge'
      end
    end

    it 'reloads the configured service' do
      expect(chef_run.cookbook_file('/etc/varnish/default.vcl')).to notify('service[edge]').to(:reload).delayed
    end

    it { is_expected.to create_cookbook_file('/etc/varnish/default.vcl') }
  end

  context 'unconfigure action' do
    recipe do
      vcl_file 'default.vcl' do
        service_name 'edge'
        action :unconfigure
      end
    end

    it 'reloads the configured service after deletion' do
      expect(chef_run.file('/etc/varnish/default.vcl')).to notify('service[edge]').to(:reload).delayed
    end

    it { is_expected.to delete_file('/etc/varnish/default.vcl') }
  end
end
