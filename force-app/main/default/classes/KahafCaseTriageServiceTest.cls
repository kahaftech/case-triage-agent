@IsTest
private class KahafCaseTriageServiceTest {
    @IsTest
    static void triagesUrgentCase() {
        Case c = new Case(
            Subject = 'Production outage - cannot login',
            Description = 'Urgent: system down for all users',
            Origin = 'Email',
            Status = 'New'
        );
        insert c;

        Test.startTest();
        KahafCaseTriageService.Result res = KahafCaseTriageService.triageCase(c.Id);
        Test.stopTest();

        System.assertEquals('Triaged', res.status);
        System.assertEquals('High', res.priority);
        System.assert(String.isNotBlank(res.draftReply));

        Case updated = [
            SELECT Kahaf_Agent_Status__c, Kahaf_Suggested_Priority__c, Kahaf_Draft_Reply__c
            FROM Case WHERE Id = :c.Id
        ];
        System.assertEquals('Triaged', updated.Kahaf_Agent_Status__c);
        System.assertEquals('High', updated.Kahaf_Suggested_Priority__c);
    }

    @IsTest
    static void invocableQueues() {
        Case c = new Case(Subject = 'Help', Status = 'New', Origin = 'Web');
        insert c;
        KahafCaseTriageInvocable.Input inputRow = new KahafCaseTriageInvocable.Input();
        inputRow.caseId = c.Id;
        Test.startTest();
        List<KahafCaseTriageInvocable.Output> outs =
            KahafCaseTriageInvocable.run(new List<KahafCaseTriageInvocable.Input>{ inputRow });
        Test.stopTest();
        System.assertEquals(true, outs[0].queued);
    }
}
