// Run the promise review every morning at 7:00, before the desk opens.
System.schedule('Dayshift promise review', '0 0 7 * * ?', new PromiseReviewBatch());
