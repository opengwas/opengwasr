structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:06 GMT", 
        server = "uvicorn", location = "/api/jobs/fbee3e83", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "ad2813bd-d38e-444d-8a12-91c2f888202a"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"fbee3e83\",\"status_url\":\"/api/jobs/fbee3e83\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:4eaded5d77c2b23b177b2dd230a87eec7db0f69f0faea366b810e2f06ad1ccf0\",\"query_hash\":\"sha256:4eaded5d77c2b23b177b2dd230a87eec7db0f69f0faea366b810e2f06ad1ccf0\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000169, 
    starttransfer = 0.045251, total = 0.045374), cache = new.env(parent = emptyenv())), class = "httr2_response")
