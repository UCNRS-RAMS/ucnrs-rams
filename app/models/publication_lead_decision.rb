# frozen_string_literal: true

# A reviewer's decision on a FAIR Station publication lead. FAIR Station
# stores the decision; RAMS keeps one Log row per decision as an audit trail,
# written only once FAIR Station has accepted it (spec §11).
class PublicationLeadDecision
  def initialize(reserve:, user:, client:)
    @reserve = reserve
    @user = user
    @client = client
  end

  def confirm(match_id:, project:)
    result = decide(match_id, "confirmed", project_id: project&.id)
    log!("publication_lead_confirmed", result.lead, project: project)
    result
  end

  def dismiss(match_id:)
    result = decide(match_id, "dismissed")
    log!("publication_lead_dismissed", result.lead)
    result
  end

  def record_dismiss_reason(match_id:, reason:, note: nil)
    result = decide(match_id, "dismissed", dismiss_reason: reason, note: note)
    log!("publication_lead_dismiss_reason_updated", result.lead)
    result
  end

  def restore(match_id:)
    result = decide(match_id, "pending")
    log!("publication_lead_restored", result.lead)
    result
  end

  private

  attr_reader :reserve, :user, :client

  def decide(match_id, status, **options)
    client.decide(
      match_id: match_id,
      reserve_id: reserve.id,
      status: status,
      user: user,
      exclude_kinds: PublicationLeads::KindGroups.excluded_kinds_at(reserve),
      **options,
    )
  end

  def log!(action, lead, project: nil)
    decision = lead.decision
    Log.create!(
      action: action,
      record: reserve,
      record_about: project,
      reserve: reserve,
      project_id: project&.id,
      user: user,
      metadata: {
        match_id: lead.match_id,
        title: lead.title,
        doi: lead.doi,
        url: lead.url,
        status: lead.status,
        rams_project_id: decision&.rams_project_id,
        dismiss_reason: decision&.dismiss_reason,
        note: decision&.note
      }.to_json,
      log: "#{user.full_name}: #{action.humanize} (FAIR Station lead #{lead.match_id}) on #{Time.current}",
    )
  end
end
