Case c = new Case(
  Subject = 'Urgent outage - checkout down',
  Description = 'Customers cannot complete checkout. Sev1.',
  Origin = 'Email',
  Status = 'New'
);
insert c;
System.debug(KahafCaseTriageService.triageCase(c.Id));
