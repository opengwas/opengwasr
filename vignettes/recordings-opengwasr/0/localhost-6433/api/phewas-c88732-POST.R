structure(list(method = "POST", url = "http://localhost:6433/api/phewas", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:18 GMT", 
        server = "uvicorn", location = "/api/jobs/3cfa621b", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "47369a50-25fb-4bb6-b9b8-1e148d937bba"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"3cfa621b\",\"status_url\":\"/api/jobs/3cfa621b\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:3c3010b4a52ae9b280f4380a7561d8a978c9262430d21e06f9c347ed54d5bfff\",\"query_hash\":\"sha256:3c3010b4a52ae9b280f4380a7561d8a978c9262430d21e06f9c347ed54d5bfff\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 7.9e-05, 
    starttransfer = 0.009976, total = 0.010218), cache = new.env(parent = emptyenv())), class = "httr2_response")
