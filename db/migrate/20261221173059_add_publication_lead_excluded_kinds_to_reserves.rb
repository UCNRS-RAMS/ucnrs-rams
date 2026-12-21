# frozen_string_literal: true

class AddPublicationLeadExcludedKindsToReserves < ActiveRecord::Migration[8.1]
  def change
    add_column :reserves, :publication_lead_excluded_kinds, :json, default: -> { "(json_array())" }, null: false,
      comment: "Groups of output types this reserve doesn't review as publication leads (PublicationLeads::KindGroups)"
  end
end
