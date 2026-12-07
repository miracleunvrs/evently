require "test_helper"

class EventCatalogTest < ActionDispatch::IntegrationTest
  setup do
    owner = User.create!(name: "Catalog", email: "#{SecureRandom.hex(8)}@example.test", password: "password123", role: "organizer")
    @events = 3.times.map { |i| Event.create!(organizer: owner, title: "PageCheck #{i}", city: "Astana", starts_at: 2.days.from_now.iso8601, capacity: 100) }
    Event.create!(organizer: owner, title: "PageCheck hidden", status: "hidden", starts_at: 2.days.from_now.iso8601, capacity: 100)
  end

  test "pagination returns only published matching events without overlaps" do
    get "/events", params: { q: "PageCheck", page: 1, per_page: 2 }
    assert_response :success
    first = response.parsed_body
    assert_equal @events.reverse.first(2).map(&:id), first["items"].map { |e| e["id"] }
    assert_equal 2, first["next_page"]
    get "/events", params: { q: "PageCheck", page: 2, per_page: 2 }
    assert_equal [ @events.first.id ], response.parsed_body["items"].map { |e| e["id"] }
    assert_nil response.parsed_body["next_page"]
  end

  test "legacy callers retain the array response" do
    get "/events", params: { q: "PageCheck" }
    assert_instance_of Array, response.parsed_body
    assert_equal 3, response.parsed_body.length
  end

  test "invalid pagination is rejected" do
    [ { page: 0 }, { page: "bad" }, { page: 1, per_page: 101 }, { page: 10001 } ].each do |params|
      get "/events", params: params
      assert_response :bad_request
    end
  end

  test "coordinates require a valid pair" do
    event = @events.first
    assert_not event.update(latitude: 91, longitude: 71)
    assert_not event.update(latitude: 51, longitude: nil)
    assert event.update(latitude: 51.09, longitude: 71.41)
    get "/events/#{event.id}"
    assert_equal 51.09, response.parsed_body["latitude"].to_f
  end
end
