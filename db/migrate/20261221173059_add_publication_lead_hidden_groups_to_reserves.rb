# frozen_string_literal: true

class AddPublicationLeadHiddenGroupsToReserves < ActiveRecord::Migration[8.1]
  def change
    add_column :reserves, :publication_lead_hidden_groups, :json, default: -> { "(json_array())" }, null: false,
      comment: "Groups of output types this reserve doesn't review as publication leads (PublicationLeads::KindGroups)"
  end
end
