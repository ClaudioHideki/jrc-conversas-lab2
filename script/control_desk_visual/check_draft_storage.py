"""Verify restricted draft storage using only ephemeral repository credentials."""
import hashlib, json, os, urllib.error, urllib.parse, urllib.request

REPO = "ClaudioHideki/jrc-conversas-lab2"
PRODUCT = "2716de59d02b1d8638ed1e2c75653fa0758ecc75"
MAIN = "e372e2392fe6b936c7404b926df6b70689ac3b65"
API = "https://api.github.com/repos/" + REPO
TOKEN = os.environ["GH_TOKEN"]
HEADERS = {"Authorization": "Bearer " + TOKEN, "Accept": "application/vnd.github+json",
           "X-GitHub-Api-Version": "2026-03-10", "Cache-Control": "no-cache"}

def call(path, body=None, method="GET"):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(API + path, data=data, headers={**HEADERS, "Content-Type": "application/json"}, method=method)
    with urllib.request.urlopen(request, timeout=45) as response:
        return json.load(response)

def anonymous_denied(url):
    request = urllib.request.Request(url, headers={"Accept": "application/vnd.github+json", "Cache-Control": "no-cache"})
    try:
        with urllib.request.urlopen(request, timeout=45) as response:
            response.read(4096)
        raise AssertionError("Draft storage is anonymously accessible; do not upload images")
    except urllib.error.HTTPError as error:
        assert error.code == 404, "Privacy was not established"

def main():
    assert os.environ["GITHUB_REPOSITORY"] == REPO
    assert os.environ["GITHUB_EVENT_NAME"] == "workflow_dispatch"
    assert os.environ["GITHUB_RUN_ATTEMPT"] == "1"
    assert os.environ["RUNNER_ENVIRONMENT"] == "github-hosted"
    assert os.environ["GITHUB_SHA"] == os.environ["EXPECTED_INFRA_SHA"]
    assert call("/branches/main")["commit"]["sha"] == MAIN
    assert call("/branches/codex/control-desk-visual-consolidada-20261217")["commit"]["sha"] == PRODUCT
    tag = "control-desk-visual-storage-20261217-" + os.environ["GITHUB_RUN_ID"]
    releases = call("/releases?per_page=100")
    assert all(row["tag_name"] != tag for row in releases)
    # The draft is a storage container, not a product release. Anchor on unchanged
    # main because GITHUB_TOKEN may not create a release targeting changed workflow files.
    # Exact image provenance must instead be proven by OCI revision and SHA-256 manifest.
    draft = call("/releases", {
        "tag_name": tag, "target_commitish": MAIN,
        "name": "Control Desk — armazenamento restrito para homologação visual",
        "body": "RASCUNHO: NÃO PUBLICAR. Contêiner de armazenamento, não release do produto. "
                "A referência da tag é apenas âncora de armazenamento na main preservada. "
                "Candidata inicial: " + PRODUCT + ". Nenhuma imagem construída ou aprovada neste preflight. "
                "A identidade final exigirá OCI revision, digest e manifesto SHA-256 após os gates.",
        "draft": True, "prerelease": True, "generate_release_notes": False, "make_latest": "false"
    }, "POST")
    release_id = draft["id"]
    assert draft["draft"] is True and draft["published_at"] is None
    assert draft["target_commitish"] == MAIN
    anonymous_denied(API + "/releases/" + str(release_id))
    content = (
        "# Recuperação futura da imagem de homologação\n\n"
        "Este rascunho está restrito a colaboradores com acesso de escrita. Não publicar.\n"
        "Nenhuma imagem foi construída ou armazenada neste teste.\n"
        "O campo target_commitish da release é apenas uma âncora de armazenamento.\n"
        "A imagem futura deverá ter revisão OCI exata do produto, digest e manifesto SHA-256.\n"
        "Após autorização e aprovação dos testes: recuperar as partes autenticadas, verificar\n"
        "todos os hashes antes de docker load e conferir arquitetura linux/amd64 e revisão OCI.\n"
        "Não executar deploy nem utilizar bancos, volumes ou credenciais de produção.\n"
    ).encode()
    digest = hashlib.sha256(content).hexdigest()
    upload = draft["upload_url"].split("{", 1)[0] + "?name=RECOVERY.md"
    assert urllib.parse.urlparse(upload).hostname == "uploads.github.com"
    request = urllib.request.Request(upload, data=content,
        headers={**HEADERS, "Content-Type": "text/markdown"}, method="POST")
    with urllib.request.urlopen(request, timeout=45) as response:
        asset = json.load(response)
    assert asset["state"] == "uploaded" and asset["size"] == len(content)
    assert asset["digest"] == "sha256:" + digest
    request = urllib.request.Request(asset["url"], headers={**HEADERS, "Accept": "application/octet-stream"})
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *args):
            return None
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=45) as response:
            recovered = response.read(len(content) + 1)
    except urllib.error.HTTPError as error:
        assert error.code == 302
        location = error.headers["Location"]
        parsed = urllib.parse.urlparse(location)
        assert parsed.scheme == "https" and parsed.hostname.endswith((".githubusercontent.com", ".blob.core.windows.net"))
        with urllib.request.urlopen(location, timeout=45) as response:
            recovered = response.read(len(content) + 1)
    assert recovered == content and hashlib.sha256(recovered).hexdigest() == digest
    anonymous_denied(asset["url"])
    anonymous_denied(asset["browser_download_url"])
    after = call("/releases/" + str(release_id))
    assert after["draft"] is True and after["published_at"] is None
    assert after["assets"] and {r["name"] for r in after["assets"]} == {"RECOVERY.md"}
    assert call("/branches/main")["commit"]["sha"] == MAIN
    print(json.dumps({"release_id": release_id, "draft": True, "published": False,
          "storage_anchor": MAIN, "candidate": PRODUCT, "instructions_asset_id": asset["id"],
          "sha256": digest, "bytes": len(content), "authenticated_recovery_verified": True,
          "anonymous_access_denied": True, "image_uploaded": False, "credentials_persisted": False}))

if __name__ == "__main__":
    main()
