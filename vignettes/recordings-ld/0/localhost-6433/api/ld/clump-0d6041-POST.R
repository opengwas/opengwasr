structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:46:21 GMT", 
        server = "uvicorn", location = "/api/jobs/6168a2c5", 
        `retry-after` = "7", `x-ogdb-cost-estimate` = "5", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "4ea0406c-4e7a-41ef-bd9b-78a93f35d308"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"6168a2c5\",\"status_url\":\"/api/jobs/6168a2c5\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:9d29cfc243f224e546b216d098ff2f66cfe1c75ece4467bc418815e8c8ab176e\",\"query_hash\":\"sha256:9d29cfc243f224e546b216d098ff2f66cfe1c75ece4467bc418815e8c8ab176e\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000249, 
    starttransfer = 0.299881, total = 0.300021), cache = new.env(parent = emptyenv())), class = "httr2_response")
