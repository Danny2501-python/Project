DEPARTMENTS = {
 "Management & Architecture": [("A00","Master Orchestrator"),("A01","Project Manager"),("A02","Solution Architect"),("A03","Workload Controller"),("A04","Context and Token Manager")],
 "Business Analysis": [("A05","BA Lead"),("A06","Banking Domain Expert"),("A07","Data Mapping Analyst"),("A08","Business Process Analyst")],
 "Data Engineering": [("A09","Ingestion Engineer"),("A10","SQL Engineer"),("A11","Python Engineer"),("A12","Data Modeling Engineer"),("A13","Pipeline Engineer")],
 "Data Governance": [("A14","Metadata Specialist"),("A15","Data Lineage Specialist"),("A16","Data Quality Specialist"),("A17","Reconciliation Specialist")],
 "Software & BI": [("A18","Backend Engineer"),("A19","Frontend Engineer"),("A20","Power BI Specialist"),("A21","Integration Engineer")],
 "Quality Assurance": [("A22","Test Automation Engineer"),("A23","Regression and Performance Tester"),("A24","Independent Code Reviewer"),("A25","UAT Specialist")],
 "Security & Operations": [("A26","Security Engineer"),("A27","DevOps Engineer"),("A28","Backup and Recovery Controller"),("A29","Audit and Documentation Specialist")]}
AGENTS=[{"id":i,"name":n,"department":d} for d,roles in DEPARTMENTS.items() for i,n in roles]
