structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:17 GMT", 
        server = "uvicorn", location = "/api/jobs/343c88c8", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "7f68bfa4-c7b4-4e31-9c98-57b7c4d681f1"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"343c88c8\",\"status_url\":\"/api/jobs/343c88c8\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:48aae86bc7bbc0073c060efd98bbc7bdd48f2a01ad8e533355531b353da2f5d2\",\"query_hash\":\"sha256:48aae86bc7bbc0073c060efd98bbc7bdd48f2a01ad8e533355531b353da2f5d2\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8e-05, 
    starttransfer = 0.013149, total = 0.013424), cache = new.env(parent = emptyenv())), class = "httr2_response")
