structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 422L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:23 GMT", 
        server = "uvicorn", `content-length` = "738", `content-type` = "application/json", 
        `x-request-id` = "d4fab1d0-458f-445e-ab8b-9b3d569d1f6e"), class = "httr2_headers"), 
    body = charToRaw("{\"error\":\"ld_ancestry_unserved\",\"analyses\":[{\"analysis\":\"OGS-00014:GCST90475125\",\"ancestry\":\"Unassigned\"}],\"message\":\"1 analysis(es) need clumping on the fly but are Unassigned or of an ancestry with no served LD resource: OGS-00014:GCST90475125 (Unassigned). LD never falls back to another ancestry: name a `store` or `ancestry` in `clump`, or leave `clump` out\",\"detail\":{\"error\":\"ld_ancestry_unserved\",\"analyses\":[{\"analysis\":\"OGS-00014:GCST90475125\",\"ancestry\":\"Unassigned\"}],\"message\":\"1 analysis(es) need clumping on the fly but are Unassigned or of an ancestry with no served LD resource: OGS-00014:GCST90475125 (Unassigned). LD never falls back to another ancestry: name a `store` or `ancestry` in `clump`, or leave `clump` out\"}}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.1e-05, 
    starttransfer = 0.004578, total = 0.004658), cache = new.env(parent = emptyenv())), class = "httr2_response")
