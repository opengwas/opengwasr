structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:44 GMT", 
        server = "uvicorn", location = "/api/jobs/8fc4b39c", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "b5e33671-bd85-4d97-a975-852a0492047d"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"8fc4b39c\",\"status_url\":\"/api/jobs/8fc4b39c\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:8d3b6b3250491c7e76e2b2d089883c94cd9efeb6e0a6e83005d21c379fec4c1b\",\"query_hash\":\"sha256:8d3b6b3250491c7e76e2b2d089883c94cd9efeb6e0a6e83005d21c379fec4c1b\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000136, 
    starttransfer = 0.020059, total = 0.020159), cache = new.env(parent = emptyenv())), class = "httr2_response")
