/**
 * Each morning, open promises whose pay-by date has passed without a
 * payment are marked broken, and the loan's owner gets a follow-up task.
 *
 * Schedule it once with scripts/apex/schedule.apex.
 */
public with sharing class PromiseReviewBatch implements Database.Batchable<SObject>, Schedulable {

    public Database.QueryLocator start(Database.BatchableContext ctx) {
        Date today = Date.today();
        return Database.getQueryLocator([
            SELECT Id, Name, Amount__c, Due_Date__c, Loan__c, Loan__r.Name, Loan__r.OwnerId
            FROM Promise__c
            WHERE Status__c = 'Open' AND Due_Date__c < :today
        ]);
    }

    public void execute(Database.BatchableContext ctx, List<Promise__c> scope) {
        List<Promise__c> broken = new List<Promise__c>();
        List<Task> followUps = new List<Task>();
        for (Promise__c p : scope) {
            broken.add(new Promise__c(Id = p.Id, Status__c = 'Broken', Resolved_On__c = Date.today()));
            followUps.add(new Task(
                WhatId = p.Loan__c,
                OwnerId = p.Loan__r.OwnerId,
                Subject = 'Promise broken: ' + p.Loan__r.Name + ' ($' + p.Amount__c.format() + ' by ' + p.Due_Date__c.format() + ')',
                ActivityDate = Date.today(),
                Priority = 'High',
                Status = 'Not Started'
            ));
        }
        update broken;
        insert followUps;
    }

    public void finish(Database.BatchableContext ctx) {}

    public void execute(SchedulableContext ctx) {
        Database.executeBatch(new PromiseReviewBatch(), 200);
    }
}
