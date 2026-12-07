class AddEventCoordinates < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :latitude, :decimal, precision: 10, scale: 7
    add_column :events, :longitude, :decimal, precision: 10, scale: 7
    add_check_constraint :events, "(latitude IS NULL AND longitude IS NULL) OR (latitude IS NOT NULL AND longitude IS NOT NULL AND latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180)", name: "events_valid_coordinates"
  end
end
