public with sharing class KahafCaseTriageInvocable {
    public class Input {
        @InvocableVariable(required=true label='Case Id')
        public Id caseId;
    }
    public class Output {
        @InvocableVariable(label='Queued')
        public Boolean queued;
        @InvocableVariable(label='Message')
        public String message;
    }

    @InvocableMethod(
        label='Kahaf: Triage Case'
        description='Queues the Kahaf Case Triage agent.'
        category='Kahaf Tech'
    )
    public static List<Output> run(List<Input> inputs) {
        List<Id> ids = new List<Id>();
        for (Input inputRow : inputs) {
            if (inputRow != null && inputRow.caseId != null) ids.add(inputRow.caseId);
        }
        if (!ids.isEmpty()) System.enqueueJob(new KahafCaseTriageQueueable(ids));
        List<Output> outs = new List<Output>();
        for (Integer i = 0; i < inputs.size(); i++) {
            Output o = new Output();
            o.queued = !ids.isEmpty();
            o.message = o.queued ? 'Queued Case Triage' : 'No Case Id';
            outs.add(o);
        }
        return outs;
    }
}
