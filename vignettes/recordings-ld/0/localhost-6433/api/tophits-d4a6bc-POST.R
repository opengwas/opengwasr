structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 422L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:05 GMT", 
        server = "uvicorn", `content-length` = "738", `content-type` = "application/json", 
        `x-request-id` = "3d30eec9"), class = "httr2_headers"), 
    body = charToRaw("{\"error\":\"ld_ancestry_unserved\",\"analyses\":[{\"analysis\":\"OGS-00014:GCST90475125\",\"ancestry\":\"Unassigned\"}],\"message\":\"1 analysis(es) need clumping on the fly but are Unassigned or of an ancestry with no served LD resource: OGS-00014:GCST90475125 (Unassigned). LD never falls back to another ancestry: name a `store` or `ancestry` in `clump`, or leave `clump` out\",\"detail\":{\"error\":\"ld_ancestry_unserved\",\"analyses\":[{\"analysis\":\"OGS-00014:GCST90475125\",\"ancestry\":\"Unassigned\"}],\"message\":\"1 analysis(es) need clumping on the fly but are Unassigned or of an ancestry with no served LD resource: OGS-00014:GCST90475125 (Unassigned). LD never falls back to another ancestry: name a `store` or `ancestry` in `clump`, or leave `clump` out\"}}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 7.9e-05, 
    starttransfer = 0.006688, total = 0.006907), cache = new.env(parent = emptyenv())), class = "httr2_response")
