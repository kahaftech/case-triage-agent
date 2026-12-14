/**
 * Case Triage agent — classifies Priority/Type and stores a draft reply for human send.
 */
public with sharing class KahafCaseTriageService {
    public static final String AGENT_KEY = 'Case_Triage';

    public class Result {
        public Id caseId;
        public String priority;
        public String typeValue;
        public String draftReply;
        public String status;
        public String message;
    }

    public static Result triageCase(Id caseId) {
        Result out = new Result();
        out.caseId = caseId;

        if (!KahafAgentConfig.isActive(AGENT_KEY)) {
            out.status = 'Skipped';
            out.message = 'Agent inactive';
            return out;
        }

        Case c = [
            SELECT Id, Subject, Description, Priority, Type, Origin, Status,
                   Kahaf_Suggested_Priority__c, Kahaf_Suggested_Type__c,
                   Kahaf_Draft_Reply__c, Kahaf_Agent_Status__c
            FROM Case
            WHERE Id = :caseId
            LIMIT 1
        ];

        Heuristic triage = classifyHeuristic(c);

        KahafLlmClient.Request req = new KahafLlmClient.Request();
        req.systemPrompt = KahafAgentConfig.systemPrompt(
            AGENT_KEY,
            'Triage Salesforce cases. Return JSON: priority, type, draftReply.'
        );
        req.userPrompt = JSON.serialize(new Map<String, Object>{
            'subject' => c.Subject,
            'description' => c.Description,
            'origin' => c.Origin,
            'currentPriority' => c.Priority,
            'currentType' => c.Type,
            'heuristic' => new Map<String, Object>{
                'priority' => triage.priority,
                'type' => triage.typeValue,
                'draftReply' => triage.draftReply
            }
        });

        KahafLlmClient.Response llm = KahafLlmClient.complete(AGENT_KEY, req);
        Parsed parsed = parseLlmOrHeuristic(llm, triage);

        c.Kahaf_Suggested_Priority__c = parsed.priority;
        c.Kahaf_Suggested_Type__c = parsed.typeValue;
        c.Kahaf_Draft_Reply__c = parsed.draftReply;
        c.Kahaf_Agent_Status__c = 'Triaged';

        if (KahafAgentConfig.autoApply(AGENT_KEY)) {
            c.Priority = mapPriority(parsed.priority);
            if (String.isNotBlank(parsed.typeValue)) {
                c.Type = parsed.typeValue;
            }
        }

        // Status notes for agents — never EmailMessage send
        String note = 'Kahaf Case Triage [' + parsed.priority + ' / ' + parsed.typeValue + ']: draft ready for human send.';
        c.Description = String.isBlank(c.Description) ? note : c.Description + '\n\n' + note;

        update c;

        out.priority = parsed.priority;
        out.typeValue = parsed.typeValue;
        out.draftReply = parsed.draftReply;
        out.status = 'Triaged';
        out.message = llm.ok ? 'ok' : 'triaged_with_heuristic:' + llm.errorMessage;
        return out;
    }

    private static String mapPriority(String suggested) {
        if (suggested == 'High') return 'High';
        if (suggested == 'Low') return 'Low';
        return 'Medium';
    }

    @TestVisible
    private class Heuristic {
        String priority;
        String typeValue;
        String draftReply;
    }

    @TestVisible
    private class Parsed {
        String priority;
        String typeValue;
        String draftReply;
    }

    @TestVisible
    private static Heuristic classifyHeuristic(Case c) {
        String blob = ((c.Subject == null ? '' : c.Subject) + ' ' +
            (c.Description == null ? '' : c.Description)).toLowerCase();

        Heuristic h = new Heuristic();
        h.priority = 'Medium';
        h.typeValue = 'Question';

        if (blob.contains('outage') || blob.contains('down') || blob.contains('urgent') ||
            blob.contains('cannot login') || blob.contains('can\'t login') || blob.contains('sev1')) {
            h.priority = 'High';
            h.typeValue = 'Problem';
        } else if (blob.contains('feature') || blob.contains('enhancement') || blob.contains('request')) {
            h.priority = 'Low';
            h.typeValue = 'Feature Request';
        } else if (blob.contains('error') || blob.contains('bug') || blob.contains('broken')) {
            h.priority = 'Medium';
            h.typeValue = 'Problem';
        }

        String who = 'there';
        h.draftReply =
            'Hi ' + who + ',\n\nThanks for contacting support. We have received your case' +
            (String.isBlank(c.Subject) ? '' : ' regarding "' + c.Subject + '"') +
            '. A specialist is reviewing it and will follow up shortly.\n\n' +
            'Suggested priority: ' + h.priority + ' (' + h.typeValue + ').\n\n' +
            'Best regards,\nSupport';
        return h;
    }

    @TestVisible
    private static Parsed parseLlmOrHeuristic(KahafLlmClient.Response llm, Heuristic heuristic) {
        Parsed parsed = new Parsed();
        parsed.priority = heuristic.priority;
        parsed.typeValue = heuristic.typeValue;
        parsed.draftReply = heuristic.draftReply;

        if (llm == null || !llm.ok || String.isBlank(llm.text) || llm.text.contains('"stub":true')) {
            return parsed;
        }
        try {
            String jsonText = llm.text;
            Integer start = jsonText.indexOf('{');
            Integer last = jsonText.lastIndexOf('}');
            if (start >= 0 && last > start) {
                jsonText = jsonText.substring(start, last + 1);
            }
            Map<String, Object> m = (Map<String, Object>) JSON.deserializeUntyped(jsonText);
            if (m.get('priority') != null) parsed.priority = String.valueOf(m.get('priority'));
            if (m.get('type') != null) parsed.typeValue = String.valueOf(m.get('type'));
            if (m.get('draftReply') != null) parsed.draftReply = String.valueOf(m.get('draftReply'));
        } catch (Exception e) {
            parsed.draftReply = heuristic.draftReply + '\n\n(LLM parse fallback)';
        }
        return parsed;
    }
}
