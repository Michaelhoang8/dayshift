/**
 * Keeps each loan's queue priority current, settles promises when a payment
 * arrives, and raises a task when a loan slides into 60 or 90 days late.
 */
public with sharing class LoanTriggerHandler {

    public static void beforeSave(List<Loan__c> loans) {
        for (Loan__c l : loans) {
            l.Priority__c = LoanPriority.score(l);
        }
    }

    public static void afterUpdate(List<Loan__c> loans, Map<Id, Loan__c> before) {
        Map<Id, Loan__c> paid = new Map<Id, Loan__c>();
        List<Task> tasks = new List<Task>();
        for (Loan__c l : loans) {
            Loan__c old = before.get(l.Id);
            if (l.Last_Payment_Date__c != null && l.Last_Payment_Date__c != old.Last_Payment_Date__c) {
                paid.put(l.Id, l);
            }
            if (worse(old.Bucket__c, l.Bucket__c) && (l.Bucket__c == 'D60' || l.Bucket__c == 'D90') && l.Status__c == 'A') {
                tasks.add(new Task(
                    WhatId = l.Id,
                    OwnerId = l.OwnerId,
                    Subject = (l.Bucket__c == 'D90' ? 'Now 90 days late: ' : 'Now 60 days late: ') + l.Name,
                    ActivityDate = Date.today().addDays(1),
                    Priority = l.Bucket__c == 'D90' ? 'High' : 'Normal',
                    Status = 'Not Started'
                ));
            }
        }
        if (!paid.isEmpty()) {
            settlePromises(paid);
        }
        insert tasks;
    }

    /** A payment of at least the promised amount, on or before the date, keeps the promise. */
    static void settlePromises(Map<Id, Loan__c> paid) {
        List<Promise__c> kept = new List<Promise__c>();
        for (Promise__c p : [
            SELECT Id, Loan__c, Amount__c, Due_Date__c FROM Promise__c
            WHERE Status__c = 'Open' AND Loan__c IN :paid.keySet()
        ]) {
            Loan__c l = paid.get(p.Loan__c);
            if (l.Last_Payment_Amount__c >= p.Amount__c && l.Last_Payment_Date__c <= p.Due_Date__c) {
                kept.add(new Promise__c(Id = p.Id, Status__c = 'Kept', Resolved_On__c = l.Last_Payment_Date__c));
            }
        }
        update kept;
    }

    static final List<String> ORDER = new List<String>{ 'CUR', 'D01', 'D30', 'D60', 'D90' };

    @TestVisible
    static Boolean worse(String before, String after) {
        return ORDER.indexOf(after) > ORDER.indexOf(before);
    }
}
