# frozen_string_literal: true

class AddPublicationLeadsToReservesAndPersonnel < ActiveRecord::Migration[8.1]
  def change
    add_column :reserves, :leads_enabled, :boolean, default: false, null: false,
      comment: "Shows FAIR Station publication leads on Annual Report Part 5"
    add_column :reserve_personnel, :review_publication_leads, :boolean, default: false, null: false,
      comment: "Can confirm and dismiss FAIR Station publication leads"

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
