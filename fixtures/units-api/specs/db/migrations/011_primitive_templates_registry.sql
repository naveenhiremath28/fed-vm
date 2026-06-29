-- 011 — primitive_templates registry (federation refactor).
--
-- The saga "recipe" (steps, opSeqs, compensation branches, status policy,
-- capability defaults, participant roles) used to be hardcoded in the Go planner
-- (operation_planner.go BuildTransferPlan / buildProxyRecordPlan /
-- BuildDomainLifecyclePlan). It now lives here, one registry per instance,
-- seeded below. The planner reads `definition` and instantiates the per-request
-- dynamic parts (txnId, route, participants, asset selector). The `definition`
-- JSON deserializes directly into the Go primitive.Step / CompensationPolicy /
-- StatusPolicy structs, so instantiated plans are identical to the old hardcode.

CREATE TABLE IF NOT EXISTS primitive_templates (
    template_name    VARCHAR(128) NOT NULL,
    template_version VARCHAR(32)  NOT NULL,
    definition       JSONB        NOT NULL,
    status           VARCHAR(16)  NOT NULL DEFAULT 'active',
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    PRIMARY KEY (template_name, template_version)
);

-- two_party_prepare_commit@2.0 — the cross-instance FT/NFT/voucher transfer saga.
INSERT INTO primitive_templates (template_name, template_version, definition, status)
VALUES ('two_party_prepare_commit', '2.0', $json$
{
  "operationName": "transfer",
  "participantRoles": ["source", "destination"],
  "uniqueOwnershipSuppressesCommitRefund": true,
  "capabilityDefaults": {
    "source": {"template": "two_party_prepare_commit", "methods": ["Lock", "CommitDebit", "Unlock", "Credit"]},
    "destination": {"template": "two_party_prepare_commit", "methods": ["CreateIncoming", "CommitCredit", "RejectIncoming"]}
  },
  "steps": [
    {"opSeq": 1, "method": "Lock", "calleeRole": "source", "timeoutMs": 30000, "payload": {}},
    {"opSeq": 2, "method": "CreateIncoming", "calleeRole": "destination", "dependsOn": [1], "proofRefs": {"proofOfLock": 1}, "timeoutMs": 30000, "payload": {}},
    {"opSeq": 3, "method": "CommitDebit", "calleeRole": "source", "dependsOn": [2], "inputRefs": {"lockOpSeq": 1}, "retryPolicy": {"maxAttempts": 5, "initialBackoffMs": 1000, "maxBackoffMs": 30000, "maxDurationMs": 300000}, "payload": {}},
    {"opSeq": 4, "method": "CommitCredit", "calleeRole": "destination", "dependsOn": [3], "inputRefs": {"incomingOpSeq": 2}, "proofRefs": {"commitProof": 3}, "retryPolicy": {"maxAttempts": 5, "initialBackoffMs": 1000, "maxBackoffMs": 30000, "maxDurationMs": 300000}, "payload": {}}
  ],
  "compensationPolicy": {
    "pointOfNoReturnOpSeq": 3,
    "prepareFailure": [
      {"opSeq": 102, "method": "RejectIncoming", "calleeRole": "destination", "ifCompleted": 2, "payload": {"senderTxnId": "$.txnId", "senderOpSeq": 1, "reason": "prepare_failed"}},
      {"opSeq": 101, "method": "Unlock", "calleeRole": "source", "ifCompleted": 1, "payload": {"txnId": "$.txnId", "opSeq": 1, "lockOpSeq": 1, "reason": "prepare_failed"}}
    ],
    "commitFailure": {
      "queryDestinationStatus": {"recipientRole": "destination", "opSeqRef": 4},
      "unknownStatus": "STUCK",
      "notCommittedSteps": [
        {"opSeq": 201, "method": "Credit", "calleeRole": "source", "payload": {"reversesTxn": "$.txnId", "reason": "destination_not_committed"}},
        {"opSeq": 202, "method": "RejectIncoming", "calleeRole": "destination", "payload": {"senderTxnId": "$.txnId", "senderOpSeq": 1, "reason": "source_reversed"}}
      ]
    }
  },
  "statusPolicy": {"initial": "SUBMITTED", "afterStep": {"2": "PREPARED", "3": "COMMITTING", "4": "COMMITTED"}, "onAbort": "ABORTED", "onStuck": "STUCK"}
}
$json$::jsonb, 'active')
ON CONFLICT (template_name, template_version) DO NOTHING;

-- proxy_record@2.0 — proxy-ledger (stablecoin) transfer saga.
INSERT INTO primitive_templates (template_name, template_version, definition, status)
VALUES ('proxy_record', '2.0', $json$
{
  "operationName": "transfer",
  "participantRoles": ["source", "destination"],
  "capabilityDefaults": {
    "source": {"template": "proxy_record", "methods": ["RecordProxyEntry", "Debit"]},
    "destination": {"template": "proxy_record", "methods": ["RecordProxyEntry", "Credit"]}
  },
  "steps": [
    {"opSeq": 1, "method": "RecordProxyEntry", "calleeRole": "source", "timeoutMs": 30000, "payload": {}},
    {"opSeq": 2, "method": "Debit", "calleeRole": "source", "dependsOn": [1], "timeoutMs": 30000, "payload": {"reversesTxn": "$.txnId", "reason": "proxy_record_confirmed"}},
    {"opSeq": 3, "method": "RecordProxyEntry", "calleeRole": "destination", "dependsOn": [2], "proofRefs": {"sourceProxyRecord": 1}, "timeoutMs": 30000, "payload": {}},
    {"opSeq": 4, "method": "Credit", "calleeRole": "destination", "dependsOn": [3], "proofRefs": {"destinationProxyRecord": 3}, "timeoutMs": 30000, "payload": {"reversesTxn": "$.txnId", "reason": "proxy_record_confirmed"}}
  ],
  "statusPolicy": {"initial": "SUBMITTED", "afterStep": {"1": "PROXY_RECORDED", "2": "SOURCE_DEBITED", "3": "DESTINATION_RECORDED", "4": "COMMITTED"}, "onAbort": "ABORTED", "onStuck": "STUCK"}
}
$json$::jsonb, 'active')
ON CONFLICT (template_name, template_version) DO NOTHING;

-- domain_lifecycle@2.0 — single-step local domain-state lifecycle (loan programs).
-- operationName is empty → the instantiator uses the request's operation verb.
INSERT INTO primitive_templates (template_name, template_version, definition, status)
VALUES ('domain_lifecycle', '2.0', $json$
{
  "operationName": "",
  "participantRoles": ["source"],
  "capabilityDefaults": {
    "source": {"template": "domain_lifecycle", "methods": ["DomainLifecycle"]},
    "destination": {"template": "domain_lifecycle", "methods": ["DomainLifecycle"]}
  },
  "steps": [
    {"opSeq": 1, "method": "DomainLifecycle", "calleeRole": "source", "timeoutMs": 30000, "payload": {}}
  ],
  "statusPolicy": {"initial": "SUBMITTED", "afterStep": {"1": "COMMITTED"}, "onAbort": "ABORTED", "onStuck": "STUCK"}
}
$json$::jsonb, 'active')
ON CONFLICT (template_name, template_version) DO NOTHING;
