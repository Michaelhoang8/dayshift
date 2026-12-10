@IsTest
private class PromiseReviewBatchTest {

    @IsTest
    static void overduePromisesAreBrokenAndFollowedUp() {
        Loan__c l = DayshiftTestData.loan('CU10000001', 'D30', 40, 500);
        insert l;
        Promise__c late = new Promise__c(Loan__c = l.Id, Amount__c = 200, Due_Date__c = Date.today().addDays(-1), Status__c = 'Open');
        Promise__c notYet = new Promise__c(Loan__c = l.Id, Amount__c = 200, Due_Date__c = Date.today().addDays(3), Status__c = 'Open');
        insert new List<Promise__c>{ late, notYet };

        Test.startTest();
        Database.executeBatch(new PromiseReviewBatch());
        Test.stopTest();

        Assert.areEqual('Broken', [SELECT Status__c FROM Promise__c WHERE Id = :late.Id].Status__c);
        Assert.areEqual('Open', [SELECT Status__c FROM Promise__c WHERE Id = :notYet.Id].Status__c);
        List<Task> t = [SELECT Subject, Priority FROM Task WHERE WhatId = :l.Id];
        Assert.areEqual(1, t.size());
        Assert.isTrue(t[0].Subject.startsWith('Promise broken: CU10000001'));
    }

    @IsTest
    static void canBeScheduled() {
        Test.startTest();
        Id jobId = System.schedule('Promise review test', '0 0 7 * * ?', new PromiseReviewBatch());
        Test.stopTest();
        Assert.isNotNull(jobId);
    }

    @IsTest
    static void aPromiseWithNoDateIsGivenOneAWeekOut() {
        Loan__c l = DayshiftTestData.loan('CU10000002', 'D01', 9, 80);
        insert l;
        Promise__c p = new Promise__c(Loan__c = l.Id, Amount__c = 80, Status__c = 'Open');
        insert p;   // the "Promise: default pay-by date" flow fills in the date
        Assert.areEqual(Date.today().addDays(7), [SELECT Due_Date__c FROM Promise__c WHERE Id = :p.Id].Due_Date__c);
    }
}
