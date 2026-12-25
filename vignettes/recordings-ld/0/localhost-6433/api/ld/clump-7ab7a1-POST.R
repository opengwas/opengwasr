structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:59:04 GMT", 
        server = "uvicorn", location = "/api/jobs/61a1e3dc", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "bbfee161-5a2d-4a45-a491-7f284beb9e3a"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"61a1e3dc\",\"status_url\":\"/api/jobs/61a1e3dc\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:4dd3daa2c5ead4ea8cd4b7f65c787a80fc334dad2efa848ded8ad0293d262215\",\"query_hash\":\"sha256:4dd3daa2c5ead4ea8cd4b7f65c787a80fc334dad2efa848ded8ad0293d262215\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.7e-05, 
    starttransfer = 0.011718, total = 0.011761), cache = new.env(parent = emptyenv())), class = "httr2_response")
