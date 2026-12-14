public with sharing class KahafCaseTriageQueueable implements Queueable {
    private List<Id> caseIds;
    public KahafCaseTriageQueueable(List<Id> caseIds) {
        this.caseIds = caseIds == null ? new List<Id>() : caseIds;
    }
    public void execute(QueueableContext context) {
        for (Id caseId : caseIds) {
            try {
                KahafCaseTriageService.triageCase(caseId);
            } catch (Exception e) {
                try {
                    update new Case(Id = caseId, Kahaf_Agent_Status__c = 'Error', Kahaf_Draft_Reply__c = e.getMessage());
                } catch (Exception ignore) {
                }
            }
        }
    }
}
