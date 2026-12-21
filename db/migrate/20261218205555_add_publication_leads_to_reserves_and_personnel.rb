# frozen_string_literal: true

class AddPublicationLeadsToReservesAndPersonnel < ActiveRecord::Migration[8.1]
  def change
    # There's deliberately no screen for this switch (spec D19). It stays off
    # in production until FAIR Station has a production API, and then a
    # developer turns it on for chosen reserves from the console.
    add_column :reserves, :leads_enabled, :boolean, default: false, null: false,
      comment: "Shows FAIR Station publication leads on Annual Report Part 5"
    add_column :reserve_personnel, :review_publication_leads, :boolean, default: false, null: false,
      comment: "Can confirm and dismiss FAIR Station publication leads"

    # Existing Administrators become reviewers at every reserve, including
    # ones with leads off. The flag does nothing until leads are on there.
    reversible do |direction|
      direction.up do
        execute(<<~SQL.squish)
          UPDATE reserve_personnel
          SET review_publication_leads = TRUE
          WHERE role = 'Administrator'
        SQL
      end
    end
  end
end
