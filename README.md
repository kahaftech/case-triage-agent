# case-triage-agent

Salesforce AI **Case Triage** reference from [Kahaf Tech](https://www.kahaftech.com) — classifies Service Cloud Case **Priority** / **Type** and stores a **draft reply** for a human to send.

## What it does

| Step | Behavior |
|------|----------|
| 1 | Read Case subject, description, origin |
| 2 | Suggest Priority + Type |
| 3 | Store draft reply on `Kahaf_Draft_Reply__c` |
| 4 | Optionally auto-apply Priority/Type when `Auto_Apply__c` is true |

**Never sends** EmailMessage / customer email from this package.

## Architecture

```
Flow / Agentforce → KahafCaseTriageInvocable → Queueable → KahafCaseTriageService
                                                              │
                                              Heuristic + KahafLlmClient (Stub│OpenAI│Claude)
                                                              │
                                                              ▼
                                               Case fields (suggestions + draft)
```

## Deploy

```bash
sf org login web --alias kahaf-sandbox
sf project deploy start --source-dir force-app --target-org kahaf-sandbox
sf org assign permset --name Kahaf_Case_Triage_Agent --target-org kahaf-sandbox
sf apex run test --class-names KahafCaseTriageServiceTest,KahafLlmClientTest,KahafAgentConfigTest --wait 20 --target-org kahaf-sandbox
sf apex run --file scripts/apex/triageSampleCase.apex --target-org kahaf-sandbox
```

### Scratch org

```bash
sf org create scratch --definition-file config/project-scratch-def.json --alias kahaf-case-scratch --set-default
sf project deploy start --source-dir force-app
sf org assign permset --name Kahaf_Case_Triage_Agent
```

## Wire a Flow

1. Record-Triggered Flow on **Case** (created).
2. Action **Kahaf: Triage Case** with Case Id.
3. Agents review `Kahaf_Draft_Reply__c` and send manually (or via your existing console).

## LLM providers

Default `Provider__c = Stub` uses keyword heuristics (outage/urgent → High, feature → Low, etc.).

Point Named Credential `Kahaf_LLM` at OpenAI or Anthropic and set Custom Metadata **Case_Triage** Provider/Model to enable LLM drafts.

## Guardrails

- Drafts only — send requires a human
- Escalation / VIP rules in your org stay authoritative (`Auto_Apply__c` defaults false)
- Expandable via `KahafCaseTriageService.triageCase` for batch backfills

## License

MIT — Kahaf Tech Salesforce AI Agent Pilot reference.
