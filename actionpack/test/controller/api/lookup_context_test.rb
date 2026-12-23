# frozen_string_literal: true

require "abstract_unit"

class LookupContextApiController < ActionController::API
  around_action { |_, action| I18n.with_locale(:da, &action) }

  def request_formats
    render plain: [formats, lookup_context.formats].inspect
  end

  def changed_formats
    self.formats = [:xml]
    changed = formats
    self.formats = [:html]
    render plain: [changed, lookup_context.formats].inspect
  end

  def current_locale
    render plain: lookup_context.locale.inspect
  end
end

class LookupContextApiTest < ActionController::TestCase
  tests LookupContextApiController

  def test_formats_are_those_of_the_request
    get :request_formats, format: :json
    assert_equal [[:json], [:json]].inspect, response.body
    get :request_formats, format: :xml
    assert_equal [[:xml], [:xml]].inspect, response.body
  end

  def test_formats_can_be_changed_before_and_after_the_lookup_context_is_used
    get :changed_formats
    assert_equal [[:xml], [:html]].inspect, response.body
  end

  def test_locale_is_the_one_the_lookup_context_is_first_used_with
    get :current_locale
    assert_equal ":da", response.body
  end
end
