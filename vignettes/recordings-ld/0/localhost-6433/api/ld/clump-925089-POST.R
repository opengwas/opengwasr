structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:56 GMT", 
        server = "uvicorn", location = "/api/jobs/4d51c0df", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "18a487a2-fa95-4276-a300-54c95e214f21"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"4d51c0df\",\"status_url\":\"/api/jobs/4d51c0df\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:8b2bc5a39225f121af6a2375437bf5ed34effae6dbeaf16d75423eefb303084e\",\"query_hash\":\"sha256:8b2bc5a39225f121af6a2375437bf5ed34effae6dbeaf16d75423eefb303084e\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000236, 
    starttransfer = 0.098191, total = 0.098321), cache = new.env(parent = emptyenv())), class = "httr2_response")
