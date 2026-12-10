trigger LoanTrigger on Loan__c (before insert, before update, after update) {
    if (Trigger.isBefore) {
        LoanTriggerHandler.beforeSave(Trigger.new);
    } else if (Trigger.isAfter && Trigger.isUpdate) {
        LoanTriggerHandler.afterUpdate(Trigger.new, Trigger.oldMap);
    }
}
