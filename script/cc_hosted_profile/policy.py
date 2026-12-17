"""Public-safe policy: private values are inputs, never console output."""
import hashlib,json,re
from pathlib import PurePosixPath
PUBLIC_REPOSITORY="ClaudioHideki/jrc-conversas-lab2"
PROFILE_NAME="hosted-public-private-evidence-v1"
MODES={"pilot","native","browser","image"}
MIN_RAM=8*1024**3
MIN_DISK=3*1024**3
RESERVE_RAM=750*1024**2
RESERVE_DISK=750_000_000
class Denied(Exception):
    def __init__(self,code):
        self.code=code
        super().__init__(code)
def require(condition,code):
    if not condition:raise Denied(code)
def sha(value):
    require(isinstance(value,str)and re.fullmatch("[0-9a-f]{40}",value)is not None,"E_IDENTITY")
    return value
def repository(value):
    require(isinstance(value,str)and re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+",value)is not None,"E_DESTINATION")
    return value
def relative_path(value):
    require(isinstance(value,str)and value and "\\"not in value and "\0"not in value and ":"not in value,"E_PATH")
    path=PurePosixPath(value)
    require(bool(path.parts)and not path.is_absolute()and str(path)==value and all(x not in[".","..",""]for x in path.parts),"E_PATH")
    require(path.parts[0]not in[".git",".env","storage"],"E_PATH")
    return value
def unique_json(raw):
    def pairs(items):
        result={}
        for key,value in items:
            require(key not in result,"E_CONTROL");result[key]=value
        return result
    try:return json.loads(raw,object_pairs_hook=pairs)
    except (ValueError,TypeError):raise Denied("E_CONTROL")from None
def validate_control(control,context,private_repository,private_sha):
    require(isinstance(control,dict)and type(control.get("version"))is int and control.get("version")==1 and control.get("enabled")is True,"E_DISABLED")
    execution=control["execution"]
    require(context.get("GITHUB_ACTIONS")=="true"and context.get("RUNNER_ENVIRONMENT")=="github-hosted"and context.get("RUNNER_OS")=="Linux","E_CONTEXT")
    require(context.get("GITHUB_REPOSITORY")==PUBLIC_REPOSITORY==execution["repository"],"E_CONTEXT")
    require(str(context.get("GITHUB_REPOSITORY_ID"))==str(execution["repository_id"]),"E_CONTEXT")
    require(context.get("GITHUB_EVENT_NAME")=="workflow_dispatch"and context.get("GITHUB_RUN_ATTEMPT")=="1","E_CONTEXT")
    require(context.get("GITHUB_ACTOR")in execution["actors"],"E_ACTOR")
    require(context.get("GITHUB_REF")==execution["ref"]and execution["ref"].startswith("refs/heads/codex/"),"E_CONTEXT")
    require(sha(context.get("GITHUB_SHA"))==sha(execution["profile_sha"]),"E_IDENTITY")
    require(sha(context.get("EXPECTED_PROFILE_SHA"))==execution["profile_sha"],"E_IDENTITY")
    require(sha(context.get("EXPECTED_PRODUCT_SHA"))==sha(control["product"]["sha"]),"E_IDENTITY")
    require(control["product"]["repository"]==PUBLIC_REPOSITORY,"E_IDENTITY")
    require(context.get("MODE")in MODES and context["MODE"]in control["allowed_modes"],"E_MODE")
    if context["MODE"]=="image":
        require(control.get("image_admission",{}).get("approved")is True,"E_IMAGE_GATE")
        require(control["image_admission"]["product_sha"]==control["product"]["sha"],"E_IMAGE_GATE")
        require(control["image_admission"].get("all_native_gates_verified")is True,"E_IMAGE_GATE")
        require(control["image_admission"].get("all_visual_gates_verified")is True,"E_IMAGE_GATE")
    require(repository(private_repository)!=PUBLIC_REPOSITORY and sha(private_sha),"E_DESTINATION")
    output=control["evidence"]
    require(repository(output["repository"])!=PUBLIC_REPOSITORY,"E_DESTINATION")
    require(output["visibility"]=="private"and output["public_artifacts"]is False,"E_DESTINATION")
    require(output["include_credentials"]is False and output["include_real_customer_data"]is False,"E_DESTINATION")
    limits=control["resources"]
    require(type(limits["initial_RAM_bytes"])is int and limits["initial_RAM_bytes"]>=MIN_RAM,"E_RESOURCES")
    require(type(limits["initial_disk_bytes"])is int and limits["initial_disk_bytes"]>=MIN_DISK,"E_RESOURCES")
    require(limits["reserve_RAM_bytes"]>=RESERVE_RAM and limits["reserve_disk_bytes"]>=RESERVE_DISK,"E_RESOURCES")
    require(control.get("publish_registry")is False and control.get("deploy")is False and control.get("merge")is False,"E_PUBLICATION")
    worker=control["worker"]
    entry=relative_path(worker["entrypoint"])
    files=worker["files"]
    require(isinstance(files,list)and files and len(files)<=80,"E_CONTROL")
    names=[relative_path(row["path"])for row in files]
    require(len(names)==len(set(names))and entry in names,"E_CONTROL")
    require(all(re.fullmatch("[0-9a-f]{64}",row["sha256"])for row in files),"E_CONTROL")
    require(sum(row["bytes"]for row in files)<=4*1024**2 and all(type(row["bytes"])is int and 0<row["bytes"]<=1024**2 for row in files),"E_CONTROL")
    require(control.get("profile")==PROFILE_NAME,"E_CONTROL")
    return control
def validate_private_destination(metadata,expected_repository,expected_id):
    require(metadata.get("private")is True and metadata.get("visibility")=="private","E_DESTINATION")
    require(metadata.get("full_name")==repository(expected_repository)and metadata.get("id")==expected_id,"E_DESTINATION")
def clean_child_environment(environment):
    allowed={"PATH","HOME","LANG","LC_ALL","TZ","RUNNER_TEMP","RUNNER_OS","RUNNER_ENVIRONMENT",
      "GITHUB_ACTIONS","GITHUB_REPOSITORY","GITHUB_REPOSITORY_ID","GITHUB_EVENT_NAME","GITHUB_RUN_ID",
      "GITHUB_RUN_ATTEMPT","GITHUB_SHA","GITHUB_REF","GITHUB_ACTOR","GITHUB_WORKSPACE","CI"}
    return{key:value for key,value in environment.items()if key in allowed}
def sanitize(raw,secrets):
    text=raw.decode("utf-8",errors="replace")if isinstance(raw,bytes)else str(raw)
    for secret in sorted(set(x for x in secrets if isinstance(x,str)and len(x)>=4),key=len,reverse=True):
        text=text.replace(secret,"[REDACTED]")
    text=re.sub(r"gh[pousr]_[A-Za-z0-9_]+|github_pat_[A-Za-z0-9_]+","[REDACTED]",text)
    text=re.sub(r"(?i)(Bearer\s+)[A-Za-z0-9._~+/-]+",r"\1[REDACTED]",text)
    return text.encode()
def evidence_manifest(files):
    require(isinstance(files,dict)and files,"E_EVIDENCE")
    require(len(files)<=400,"E_EVIDENCE")
    result={}
    for name,data in files.items():
        relative_path(name)
        require(not any(key in name.lower()for key in[".private",".env","session","auth-header","credential","har.zip"]),"E_EVIDENCE")
        require(isinstance(data,bytes)and 0<len(data)<=20*1024**2,"E_EVIDENCE")
        result[name]={"bytes":len(data),"sha256":hashlib.sha256(data).hexdigest()}
    require(sum(row["bytes"]for row in result.values())<=190*1024**2,"E_EVIDENCE")
    return result
def verify_recovery(files,manifest):
    require(set(files)==set(manifest),"E_RECOVERY")
    for name,row in manifest.items():
        require(isinstance(files[name],bytes)and len(files[name])==row["bytes"]and hashlib.sha256(files[name]).hexdigest()==row["sha256"],"E_RECOVERY")
    return True
