# frozen_string_literal: true

require "isolation/abstract_unit"
require "rack/test"
require "env_helpers"

module ApplicationTests
  class ViewReloadingTest < ActiveSupport::TestCase
    include ActiveSupport::Testing::Isolation
    include Rack::Test::Methods
    include EnvHelpers

    def setup
      build_app

      app_file "config/routes.rb", <<-RUBY
        Rails.application.routes.draw do
          get 'pages/:id', to: 'pages#show'
        end
      RUBY

      app_file "app/controllers/pages_controller.rb", <<-RUBY
        class PagesController < ApplicationController
          layout false

          def show
          end
        end
      RUBY
    end

    def teardown
      teardown_app
    end

    test "views are reloaded" do
      app_file "app/views/pages/show.html.erb", <<-RUBY
        Before!
      RUBY

      with_rails_env("development") do
        require "#{app_path}/config/environment"

        get "/pages/foo"
        get "/pages/foo"
        assert_equal 200, last_response.status, last_response.body
        assert_equal "Before!", last_response.body.strip

        app_file "app/views/pages/show.html.erb", <<-RUBY
          After!
        RUBY

        get "/pages/foo"
        assert_equal 200, last_response.status
        assert_equal "After!", last_response.body.strip
      end
    end

    test "classes and routes are only reloaded if more than views changed" do
      app_file "app/views/pages/show.html.erb", "<%= render 'item' %>"
      app_file "app/views/pages/_item.html.erb", "One <%= Item.name %>"
      app_file "app/models/item.rb", "class Item; end"

      with_rails_env("development") do
        require "#{app_path}/config/environment"

        prepared = 0
        ActiveSupport::Reloader.to_prepare { prepared += 1 }

        get "/pages/foo"
        assert_equal "One Item", last_response.body.squish
        controller = PagesController

        app_file "app/views/pages/_item.html.erb", "Two <%= Item.name %>"
        get "/pages/foo"
        assert_equal "Two Item", last_response.body.squish

        app_file "app/views/pages/_item.html+phone.erb", ""
        app_file "app/views/application/_item.html.erb", "Three <%= Item.name %>"
        File.delete("#{app_path}/app/views/pages/_item.html.erb")
        get "/pages/foo"
        assert_equal "Three Item", last_response.body.squish

        assert_same controller, PagesController
        assert_equal 0, prepared

        app_file "app/views/application/_item.html.erb", "Four <%= Item.name %>"
        app_file "app/models/item.rb", "class Item; def self.name = 'changed'; end"
        get "/pages/foo"
        assert_equal "Four changed", last_response.body.squish
        assert_not_same controller, PagesController
        assert_equal 1, prepared

        get "/pages/foo"
        assert_equal "Four changed", last_response.body.squish
        assert_equal 1, prepared
      end
    end
  end
end
