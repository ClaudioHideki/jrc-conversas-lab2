"""Synthetic source-policy regressions; real APT/GPG proof is a separate Linux step."""
from copy import deepcopy
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import apt_scope as scope

STANZA = """Types: deb
URIs: mirror+file:/etc/apt/apt-mirrors.txt
Suites: noble noble-updates noble-backports noble-security
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
"""
MICROSOFT = "deb [arch=amd64 signed-by=/usr/share/keyrings/microsoft-prod.gpg] https://packages.microsoft.com/ubuntu/24.04/prod noble main\n"

class AptScopeTests(unittest.TestCase):
    def setUp(self):
        self.parent=Path(tempfile.mkdtemp(prefix="synthetic-apt-scope-",dir=os.environ["RUNNER_TEMP"]))
        self.root=self.parent/"apt";self.root.mkdir()
        (self.root/"sources.list.d").mkdir()
        self.ubuntu=self.root/"sources.list.d/ubuntu.sources";self.ubuntu.write_text(STANZA)
        self.external=self.root/"sources.list.d/microsoft-prod.list";self.external.write_text(MICROSOFT)
        (self.root/"apt-mirrors.txt").write_text("http://us-east-2.ec2.archive.ubuntu.com/ubuntu/\n")
        self.native=scope.source_module(Path(os.environ["JRC_QA_PRODUCT"]))
        self.target=self.parent/"owned"
    def prepared(self):
        return scope.prepare(self.root,self.target,self.native)
    def verification(self, report, signature_ok=True):
        self.native.prepare(self.root,"https://archive.ubuntu.com/ubuntu")
        for suite in scope.source_module(Path(os.environ["JRC_QA_PRODUCT"])).SUITES:
            (self.target/"lists"/("archive.ubuntu.com_ubuntu_dists_"+suite+"_InRelease")).write_text("SYNTHETIC signed-index fixture only")
        def output(args, **_options):
            if args[0]=="apt-config":return Path(report["config_file"]).read_text()
            if args[0]=="dpkg-query":return "installed|SYNTHETIC-1.0"
            raise AssertionError(args)
        def run(args, **_options):
            if args[0]=="gpgv":
                return type("Result",(),{"returncode":0 if signature_ok else 1,"stdout":"[GNUPG:] VALIDSIG SYNTHETIC"})()
            self.assertEqual(args,["sudo","apt-get","check"])
            return type("Result",(),{"returncode":0})()
        return patch.object(scope.subprocess,"check_output",side_effect=output),patch.object(scope.subprocess,"run",side_effect=run)
    def test_external_source_is_preserved_byte_for_byte_but_not_selected(self):
        before=self.external.read_bytes()
        result=self.prepared()
        self.assertEqual(self.external.read_bytes(),before)
        self.assertIn(str(self.external),result["excluded_sources_unchanged"])
        self.assertEqual(set(result["links"].values()),{str(self.ubuntu)})
        self.assertEqual(Path(result["configuration"]["Dir::Etc::sourcelist"]).read_bytes(),b"")
        self.assertEqual(set(result["suites"]),self.native.SUITES)
    def test_all_three_reviewed_mirrors_are_seen_through_native_source_links(self):
        report=self.prepared()
        for mirror in sorted(self.native.MIRRORS):
            self.native.prepare(self.root,mirror)
            texts=scope.input_sources(self.root)
            self.assertEqual(self.native.validate_sources(texts,self.root,mirror)["selected_mirror"],mirror)
            self.assertEqual(self.external.read_text(),MICROSOFT)
    def test_missing_security_suite_blocks_before_writing_a_scope(self):
        self.ubuntu.write_text(STANZA.replace(" noble-security",""))
        with self.assertRaisesRegex(ValueError,"four"):self.prepared()
        self.assertFalse(self.target.exists())
    def test_unknown_suite_is_blocked(self):
        self.ubuntu.write_text(STANZA.replace("noble-security","unknown"))
        with self.assertRaisesRegex(ValueError,"Unreviewed"):self.prepared()
        self.assertFalse(self.target.exists())
    def test_mixed_third_party_file_is_not_silently_rewritten(self):
        self.ubuntu.write_text(STANZA+"\nTypes: deb\nURIs: https://packages.microsoft.com/ubuntu/24.04/prod\nSuites: noble\nComponents: main\n")
        with self.assertRaisesRegex(ValueError,"third-party"):self.prepared()
        self.assertFalse(self.target.exists())
    def test_missing_or_wrong_keyring_is_refused(self):
        for value in ["", "Signed-By: /tmp/unreviewed.gpg"]:
            self.ubuntu.write_text(STANZA.replace("Signed-By: "+scope.KEYRING,value))
            with self.assertRaisesRegex(ValueError,"keyring"):self.prepared()
    def test_insecure_ubuntu_sources_are_refused(self):
        for option in ["Trusted: yes","Allow-Insecure: true","Allow-Weak: on","Allow-Downgrade-To-Insecure: 1"]:
            self.ubuntu.write_text(STANZA+option+"\n")
            with self.subTest(option=option),self.assertRaisesRegex(ValueError,"Insecure"):self.prepared()
        self.assertFalse(self.target.exists())
    def test_existing_scope_is_not_overwritten(self):
        report=self.prepared()
        before=Path(report["config_file"]).read_bytes()
        with self.assertRaisesRegex(ValueError,"Fresh"):self.prepared()
        self.assertEqual(Path(report["config_file"]).read_bytes(),before)
    def test_source_symlink_outside_apt_is_refused(self):
        self.ubuntu.unlink()
        outside=self.parent/"outside.sources";outside.write_text(STANZA)
        self.ubuntu.symlink_to(outside)
        with self.assertRaisesRegex(ValueError,"outside"):self.prepared()
    def test_classic_native_ubuntu_source_format_is_supported(self):
        self.ubuntu.unlink()
        source=self.root/"sources.list"
        source.write_text("\n".join("deb [signed-by="+scope.KEYRING+"] https://archive.ubuntu.com/ubuntu "+suite+" main" for suite in sorted(self.native.SUITES))+"\n")
        report=self.prepared()
        self.assertEqual(set(report["links"].values()),{str(source)})
    def test_effective_policy_signatures_and_installed_packages_are_required(self):
        report=self.prepared()
        first,second=self.verification(report)
        with first,second:
            proof=scope.verify(report,self.native,self.root)
        self.assertTrue(proof["verified"])
        self.assertEqual(set(proof["signed_inrelease"]),self.native.SUITES)
        self.assertEqual(set(proof["installed_packages"]),set(scope.PACKAGES))
        self.assertTrue(proof["unrelated_sources_preserved"])
    def test_modified_external_source_blocks_verification(self):
        report=self.prepared();first,second=self.verification(report)
        self.external.write_text(MICROSOFT+"# changed\n")
        with first,second,self.assertRaisesRegex(ValueError,"Unrelated"):scope.verify(report,self.native,self.root)
    def test_unexpected_active_source_blocks_verification(self):
        report=self.prepared();first,second=self.verification(report)
        (self.target/"sources.list.d/foreign.list").write_text(MICROSOFT)
        with first,second,self.assertRaisesRegex(ValueError,"Unexpected active"):scope.verify(report,self.native,self.root)
    def test_signature_failure_is_not_accepted(self):
        report=self.prepared();first,second=self.verification(report,signature_ok=False)
        with first,second,self.assertRaisesRegex(ValueError,"signature"):scope.verify(report,self.native,self.root)
    def test_missing_inrelease_is_not_accepted(self):
        report=self.prepared();first,second=self.verification(report)
        (self.target/"lists/archive.ubuntu.com_ubuntu_dists_noble-security_InRelease").unlink()
        with first,second,self.assertRaisesRegex(ValueError,"InRelease"):scope.verify(report,self.native,self.root)
    def test_insecure_effective_options_are_not_accepted(self):
        report=self.prepared();first,second=self.verification(report)
        path=Path(report["config_file"])
        path.write_text(path.read_text().replace('Acquire::https::Verify-Peer "true"','Acquire::https::Verify-Peer "false"'))
        with first,second,self.assertRaisesRegex(ValueError,"configuration mismatch"):scope.verify(report,self.native,self.root)
    def test_virtual_package_requires_the_actual_declared_installed_provider(self):
        def output(args,**_options):
            if args[:2]==["apt-cache","showpkg"]:return "Reverse Provides:\nlibvips42t64 8.15.1 (= 8.15.1)\n"
            if args[-1]=="libvips":return "not-installed|"
            if args[-2]==chr(36)+"{Provides}":return "libvips (= 8.15.1), SYNTHETIC-other"
            return "installed|8.15.1"
        with patch.object(scope.subprocess,"check_output",side_effect=output):
            self.assertEqual(scope.installed_package("libvips"),{"package":"libvips42t64","version":"8.15.1","virtual":True})
    def test_actual_apt_showpkg_trailing_header_space_and_crlf_are_supported(self):
        for ending in [" \n"," \r\n","\n"]:
            def output(args,**_options):
                if args[0]=="apt-cache":return "Package: libvips\nReverse Provides:"+ending+"libvips42t64 8.15.1 (= 8.15.1)\n"
                if args[-1]=="libvips":return "not-installed|"
                if args[-2]==chr(36)+"{Provides}":return "libvips (= 8.15.1)"
                return "installed|8.15.1"
            with self.subTest(ending=repr(ending)),patch.object(scope.subprocess,"check_output",side_effect=output):
                self.assertEqual(scope.installed_package("libvips")["package"],"libvips42t64")
    def test_virtual_metadata_without_an_installed_provider_is_not_success(self):
        def output(args,**_options):
            return "Reverse Provides:\nlibvips42t64 8.15.1\n" if args[0]=="apt-cache" else "not-installed|"
        with patch.object(scope.subprocess,"check_output",side_effect=output),self.assertRaisesRegex(ValueError,"Missing or ambiguous"):
            scope.installed_package("libvips")
    def test_installed_package_without_the_requested_provides_is_refused(self):
        def output(args,**_options):
            if args[0]=="apt-cache":return "Reverse Provides:\nlibvips42t64 8.15.1\n"
            if args[-1]=="libvips":return "not-installed|"
            if args[-2]==chr(36)+"{Provides}":return "SYNTHETIC-unrelated"
            return "installed|8.15.1"
        with patch.object(scope.subprocess,"check_output",side_effect=output),self.assertRaisesRegex(ValueError,"does not declare"):
            scope.installed_package("libvips")
    def test_ambiguous_installed_virtual_providers_are_not_accepted(self):
        def output(args,**_options):
            if args[0]=="apt-cache":return "Reverse Provides:\nprovider-a 1\nprovider-b 1\n"
            if args[-1]=="libvips":return "not-installed|"
            if args[-2]==chr(36)+"{Provides}":return "libvips"
            return "installed|1"
        with patch.object(scope.subprocess,"check_output",side_effect=output),self.assertRaisesRegex(ValueError,"ambiguous"):
            scope.installed_package("libvips")
    def test_a_missing_real_package_is_not_replaced_with_an_arbitrary_binary(self):
        def output(args,**_options):
            return "Reverse Provides:\n" if args[0]=="apt-cache" else "not-installed|"
        with patch.object(scope.subprocess,"check_output",side_effect=output),self.assertRaisesRegex(ValueError,"Required package missing"):
            scope.installed_package("libvips")
    def test_workstation_execution_is_blocked(self):
        with patch.object(scope.platform,"system",return_value="Windows"),self.assertRaisesRegex(ValueError,"runner"):scope.owned()
    def test_package_list_matches_the_native_qa_dependencies(self):
        workflow=(Path(os.environ["JRC_QA_PRODUCT"])/".github/workflows/call-center-administration.yml").read_text()
        for package in scope.PACKAGES:self.assertIn(package,workflow)
        self.assertEqual(len(scope.PACKAGES),8)

if __name__=="__main__":
    unittest.main()
