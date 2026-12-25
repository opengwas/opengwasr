structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:59:46 GMT", 
        server = "uvicorn", location = "/api/jobs/4c3475b7", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "7fcbe4e7-c8d4-4518-b4c3-80a215d64f3b"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"4c3475b7\",\"status_url\":\"/api/jobs/4c3475b7\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:9530bbf74bb8c8416085487d0b7552bba33174f18ef49fb9e8dd05a9ef1a2987\",\"query_hash\":\"sha256:9530bbf74bb8c8416085487d0b7552bba33174f18ef49fb9e8dd05a9ef1a2987\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.5e-05, 
    starttransfer = 0.014261, total = 0.014496), cache = new.env(parent = emptyenv())), class = "httr2_response")
