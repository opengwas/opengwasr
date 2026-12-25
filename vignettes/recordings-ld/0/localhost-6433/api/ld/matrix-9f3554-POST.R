structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:23 GMT", 
        server = "uvicorn", location = "/api/jobs/45b93f30", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "e197e20b-556d-4d37-9757-0a1e5a168e22"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"45b93f30\",\"status_url\":\"/api/jobs/45b93f30\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:56f4de513ec54cef8bdf5021fd22d7bd96335b417a6913749abd2defc305e9da\",\"query_hash\":\"sha256:56f4de513ec54cef8bdf5021fd22d7bd96335b417a6913749abd2defc305e9da\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.3e-05, 
    starttransfer = 0.011289, total = 0.011384), cache = new.env(parent = emptyenv())), class = "httr2_response")
