<!DOCTYPE html>
<html>
<head>
<title><#Web_Title#> - <#menu5_6_5#></title>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8">
<meta http-equiv="Pragma" content="no-cache">
<meta http-equiv="Expires" content="-1">

<link rel="shortcut icon" href="images/favicon.ico">
<link rel="icon" href="images/favicon.png">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/bootstrap.min.css">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/main.css">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/engage.itoggle.css">

<script type="text/javascript" src="/jquery.js"></script>
<script type="text/javascript" src="/bootstrap/js/bootstrap.min.js"></script>
<script type="text/javascript" src="/bootstrap/js/engage.itoggle.min.js"></script>
<script type="text/javascript" src="/state.js"></script>
<script type="text/javascript" src="/general.js"></script>
<script type="text/javascript" src="/itoggle.js"></script>
<script type="text/javascript" src="/popup.js"></script>
<script type="text/javascript" src="/help.js"></script>
<script>
var $j = jQuery.noConflict();

$j(document).ready(function() {
	init_itoggle('telnetd');
	init_itoggle('wins_enable', change_wins_enabled);
	init_itoggle('lltd_enable');
	init_itoggle('adsc_enable');
	init_itoggle('crond_enable', change_crond_enabled);
	init_itoggle('ttyd_enable', change_ttyd_enabled);
	init_itoggle('vlmcsd_enable');
	init_itoggle('smartdns_enable');
	init_itoggle('porkbun_enable');
	init_itoggle('wireguard_enable');
	init_itoggle('wireguard_lan_nat');
	init_itoggle('wireguard_webui');
	init_itoggle('napt66_enable');
	init_itoggle('watchdog_cpu');
});

</script>
<script>

<% login_state_hook(); %>
<% openssl_util_hook(); %>
var lan_ipaddr = '<% nvram_get_x("", "lan_ipaddr_t"); %>';
var http_proto = '<% nvram_get_x("", "http_proto"); %>';
var http_port = '<% nvram_get_x("", "http_lanport"); %>';
var https_port = '<% nvram_get_x("", "https_lport"); %>';

function set_wireguard_client_status(pubkey){
	var key = (pubkey || "").replace(/\s/g, "");
	var saved = document.getElementById("wireguard_client_saved");
	var empty = document.getElementById("wireguard_client_empty");
	if (!saved || !empty)
		return;
	if (key != "") {
		saved.style.display = "";
		empty.style.display = "none";
	} else {
		saved.style.display = "none";
		empty.style.display = "";
	}
}

function initial(){
	show_banner(1);
	show_menu(5,7,2);
	show_footer();
	load_body();

	if(!found_app_sshd()){
		showhide_div('row_sshd', 0);
		textarea_sshd_enabled(0);
	}else
		sshd_auth_change();

	if(found_app_nmbd()){
		showhide_div('tbl_wins', 1);
		change_wins_enabled();
	}

	if(!support_http_ssl()) {
		document.form.http_proto.value = "0";
		showhide_div('row_http_proto', 0);
		showhide_div('row_https_lport', 0);
		showhide_div('row_https_clist', 0);
		textarea_https_enabled(0);
	}else{
		if (openssl_util_found() && login_safe()) {
			if(!support_openssl_ec()) {
				var o = document.form.https_gen_rb;
				o.remove(3);
				o.remove(3);
				o.remove(3);
			}
			showhide_div('row_https_gen', 1);
		}
		http_proto_change();
	}
	change_crond_enabled();
	
	if(found_app_ttyd()){	
		$("tbl_ttyd").style.display = "";
		change_ttyd_enabled();
	}
	
	if(!found_app_vlmcsd()){
		showhide_div('div_vlmcsd', 0);
	}

	if(!found_app_smartdns()){
		showhide_div('smartdns_section_row', 0);
		showhide_div('div_smartdns', 0);
		showhide_div('smartdns_port_row', 0);
		showhide_div('smartdns_upstream_row', 0);
		showhide_div('smartdns_cache_row', 0);
		showhide_div('smartdns_tls_row', 0);
	}

	if(!found_app_porkbun()){
		showhide_div('porkbun_section_row', 0);
		showhide_div('div_porkbun', 0);
		showhide_div('porkbun_key_status_row', 0);
		showhide_div('porkbun_apikey_row', 0);
		showhide_div('porkbun_secret_row', 0);
		showhide_div('porkbun_domain_row', 0);
		showhide_div('porkbun_hosts_row', 0);
		showhide_div('porkbun_type_row', 0);
		showhide_div('porkbun_interval_row', 0);
		showhide_div('porkbun_hint_row', 0);
	}
	if(!found_app_wireguard()){
		showhide_div('wireguard_section_row', 0);
		showhide_div('div_wireguard', 0);
		showhide_div('wireguard_key_status_row', 0);
		showhide_div('wireguard_private_key_row', 0);
		showhide_div('wireguard_server_pubkey_row', 0);
		showhide_div('wireguard_port_row', 0);
		showhide_div('wireguard_address_row', 0);
		showhide_div('wireguard_peer_key_row', 0);
		showhide_div('wireguard_peer_allowed_row', 0);
		showhide_div('wireguard_client_allowed_row', 0);
		showhide_div('wireguard_endpoint_row', 0);
		showhide_div('wireguard_client_dns_row', 0);
		showhide_div('wireguard_client_status_row', 0);
		showhide_div('wireguard_generate_row', 0);
		showhide_div('wireguard_client_section_row', 0);
		showhide_div('wireguard_nat_row', 0);
		showhide_div('wireguard_webui_row', 0);
		showhide_div('wireguard_hint_row', 0);
	}

	if (document.form.smartdns_port.value == "")
		document.form.smartdns_port.value = "6053";
	if (document.form.smartdns_upstream.value == "")
		document.form.smartdns_upstream.value = "223.5.5.5 119.29.29.29";
	if (document.form.smartdns_cache.value == "")
		document.form.smartdns_cache.value = "2048";
	if (document.form.smartdns_tls_mode.value == "")
		document.form.smartdns_tls_mode.value = "0";
	if (document.form.porkbun_types.value == "")
		document.form.porkbun_types.value = "AAAA";
	if (document.getElementById("porkbun_key_saved")) {
		if (document.form.porkbun_has_key.value == "1") {
			document.getElementById("porkbun_key_saved").style.display = "";
			document.getElementById("porkbun_key_empty").style.display = "none";
		} else {
			document.getElementById("porkbun_key_saved").style.display = "none";
			document.getElementById("porkbun_key_empty").style.display = "";
		}
	}
	if (document.form.porkbun_interval.value == "")
		document.form.porkbun_interval.value = "5";
	if (document.form.wireguard_port.value == "")
		document.form.wireguard_port.value = "51820";
	if (document.form.wireguard_address.value == "")
		document.form.wireguard_address.value = "10.10.0.1/24";
	if (document.form.wireguard_peer_allowed_ips.value == "")
		document.form.wireguard_peer_allowed_ips.value = "10.10.0.2/32";
	if (document.form.wireguard_client_allowed_ips.value == "")
		document.form.wireguard_client_allowed_ips.value = "10.10.0.0/24";
	if (document.getElementById("wireguard_key_saved")) {
		if (document.form.wireguard_has_key.value == "1") {
			document.getElementById("wireguard_key_saved").style.display = "";
			document.getElementById("wireguard_key_empty").style.display = "none";
		} else {
			document.getElementById("wireguard_key_saved").style.display = "none";
			document.getElementById("wireguard_key_empty").style.display = "";
		}
	}
	set_wireguard_client_status(document.form.wireguard_peer_public_key.value);
	
	if(!found_app_napt66()){
		showhide_div('div_napt66', 0);
	}
}

function applyRule(){
	if(validForm()){
		showLoading();
		
		document.form.action_mode.value = " Apply ";
		document.form.current_page.value = "/Advanced_Services_Content.asp";
		document.form.next_page.value = "";
		
		document.form.submit();
	}
}

function validForm(){
	if(!validate_range(document.form.http_lanport, 80, 65535))
		return false;

	if (support_http_ssl()){
		var mode = document.form.http_proto.value;
		if (mode == "0" || mode == "2"){
			if(!validate_range(document.form.http_lanport, 80, 65535))
				return false;
		}
		if (mode == "1" || mode == "2"){
			if(!validate_range(document.form.https_lport, 81, 65535))
				return false;
		}
		if (mode == "2"){
			if (document.form.http_lanport.value == document.form.https_lport.value){
				alert("HTTP and HTTPS ports is equal!");
				document.form.https_lport.focus();
				document.form.https_lport.select();
				return false;
			}
		}
	}else{
		if(!validate_range(document.form.http_lanport, 80, 65535))
			return false;
	}

	if(!validate_range(document.form.smartdns_port, 1, 65535))
		return false;
	if(!validate_range(document.form.smartdns_cache, 0, 65535))
		return false;
	if(document.form.smartdns_upstream.value.replace(/\s/g, "") == ""){
		alert("SmartDNS upstream is empty!");
		document.form.smartdns_upstream.focus();
		return false;
	}

	if(document.form.porkbun_enable.value == "1"){
		if(document.form.porkbun_has_key.value != "1"){
			if(document.form.porkbun_apikey_new.value.replace(/\s/g, "") == "" || document.form.porkbun_secret_new.value.replace(/\s/g, "") == ""){
				alert("Porkbun API Key and Secret Key are required for first setup!");
				document.form.porkbun_apikey_new.focus();
				return false;
			}
		}
		if(document.form.porkbun_types.value == ""){
			alert("Porkbun record type is empty!");
			return false;
		}
		if(document.form.porkbun_domain.value.replace(/\s/g, "") == ""){
			alert("Porkbun domain is empty!");
			document.form.porkbun_domain.focus();
			return false;
		}
		if(document.form.porkbun_hosts.value.replace(/\s/g, "") == ""){
			alert("Porkbun subdomain list is empty!");
			document.form.porkbun_hosts.focus();
			return false;
		}
		if(!validate_range(document.form.porkbun_interval, 1, 1440))
			return false;
	}

	if(document.form.wireguard_enable.value == "1"){
		if(!validate_range(document.form.wireguard_port, 1, 65535))
			return false;
		if(!/^\d{1,3}(\.\d{1,3}){3}\/([1-9]|[12][0-9]|3[0-2])$/.test(document.form.wireguard_address.value)){
			alert("WireGuard interface address must be IPv4/CIDR, e.g. 10.10.0.1/24.");
			document.form.wireguard_address.focus();
			return false;
		}
		if(!/^\d{1,3}(\.\d{1,3}){3}\/([1-9]|[12][0-9]|3[0-2])$/.test(document.form.wireguard_peer_allowed_ips.value)){
			alert("WireGuard client address must be IPv4/CIDR, e.g. 10.10.0.2/32.");
			document.form.wireguard_peer_allowed_ips.focus();
			return false;
		}
		if(document.form.wireguard_client_allowed_ips.value.replace(/\s/g, "") == ""){
			alert("WireGuard client allowed IPs is required.");
			document.form.wireguard_client_allowed_ips.focus();
			return false;
		}
	}

	return true;
}

function generate_wireguard_client(){
	var endpoint = document.form.wireguard_endpoint.value.replace(/\s/g, "");
	if(endpoint == ""){
		alert("<#Adm_Svc_wireguard_endpoint_required#>");
		document.form.wireguard_endpoint.focus();
		return;
	}
	if(document.form.wireguard_client_allowed_ips.value.replace(/\s/g, "") == ""){
		alert("<#Adm_Svc_wireguard_allowed_required#>");
		document.form.wireguard_client_allowed_ips.focus();
		return;
	}
	if(!confirm("<#Adm_Svc_wireguard_generate_confirm#>"))
		return;

	var btn = document.getElementById("wireguard_gen_btn");
	btn.disabled = true;
	btn.value = "<#Adm_Svc_wireguard_generating#>";
	$j.ajax({
		type: "post",
		url: "/apply.cgi",
		data: { action_mode: " ExportConfWGClient " },
		dataType: "json",
		success: function(response) {
			var sys_result = (response != null && typeof response === 'object' && "sys_result" in response)
				? response.sys_result : -1;
			if(sys_result == 0){
				var pubkey = (response != null && typeof response === 'object' && response.client_public_key)
					? response.client_public_key : "";
				if(pubkey != ""){
					document.form.wireguard_peer_public_key.value = pubkey;
					set_wireguard_client_status(pubkey);
				}
				btn.disabled = false;
				btn.value = "<#Adm_Svc_wireguard_generate#>";
				location.href = "wireguard.conf";
				return;
			}
			alert("<#Adm_Svc_wireguard_generate_failed#>");
			btn.disabled = false;
			btn.value = "<#Adm_Svc_wireguard_generate#>";
		},
		error: function() {
			alert("<#Adm_Svc_wireguard_generate_failed#>");
			btn.disabled = false;
			btn.value = "<#Adm_Svc_wireguard_generate#>";
		}
	});
}

function done_validating(action){
	refreshpage();
}

function textarea_https_enabled(v){
	inputCtrl(document.form['httpssl.ca.crt'], v);
	inputCtrl(document.form['httpssl.dh1024.pem'], v);
	inputCtrl(document.form['httpssl.server.crt'], v);
	inputCtrl(document.form['httpssl.server.key'], v);
}

function textarea_sshd_enabled(v){
	inputCtrl(document.form['scripts.authorized_keys'], v);
}

function textarea_crond_enabled(v){
	inputCtrl(document.form['crontab.login'], v);
}

function http_proto_change(){
	var proto = document.form.http_proto.value;
	var v1 = (proto == "0" || proto == "2") ? 1 : 0;
	var v2 = (proto == "1" || proto == "2") ? 1 : 0;

	showhide_div('row_http_lport', v1);
	showhide_div('row_https_lport', v2);

	if (!login_safe())
		v2 = 0;

	showhide_div('row_https_clist', v2);
	showhide_div('tbl_https_certs', v2);
	textarea_https_enabled(v2);
}

var id_timeout_btn_gen;
function flashing_btn_gen(is_shown){
	var $btn=$j('#https_gen_bn');
	if (is_shown)
		$btn.val('Please wait...');
	else
		$btn.val('');
	id_timeout_btn_gen = setTimeout("flashing_btn_gen("+!is_shown+")", 250);
}

function reset_btn_gen(is_refresh){
	var $btn=$j('#https_gen_bn');
	$btn.removeClass('alert-error').removeClass('alert-success');
	$btn.val('<#VPNS_GenNew#>');
	if (is_refresh)
		location.href = location.href;
}

function create_server_cert() {
	if(!confirm('<#Adm_System_https_query#>'))
		return false;
	var $btn=$j('#https_gen_bn');
	flashing_btn_gen(1);
	$btn.addClass('alert-error');
	$j.ajax({
		type: "post",
		url: "/apply.cgi",
		data: {
			action_mode: " CreateCertHTTPS ",
			common_name: $('https_gen_cn').value,
			rsa_bits: $('https_gen_rb').value,
			days_valid: $('https_gen_dv').value
		},
		dataType: "json",
		error: function(xhr) {
			clearTimeout(id_timeout_btn_gen);
			$btn.val('Failed!');
			setTimeout("reset_btn_gen(0)", 1500);
		},
		success: function(response) {
			var sys_result = (response != null && typeof response === 'object' && "sys_result" in response)
				? response.sys_result : -1;
			clearTimeout(id_timeout_btn_gen);
			if(sys_result == 0){
				$btn.removeClass('alert-error').addClass('alert-success');
				$btn.val('Success!');
				setTimeout("reset_btn_gen(1)", 1000);
			}else{
				$btn.val('Failed!');
				setTimeout("reset_btn_gen(0)", 1500);
			}
		}
	});
}

function sshd_auth_change(){
	var auth = document.form.sshd_enable.value;
	var v = (auth != "0") ? 1 : 0;
	showhide_div('row_ssh_keys', v);
	if (!login_safe())
		v = 0;
	textarea_sshd_enabled(v);
}

function change_wins_enabled(){
	var v = document.form.wins_enable[0].checked;
	showhide_div('row_smb_wgrp', v);
	showhide_div('row_smb_lmb', v);
}

function change_crond_enabled(){
	var v = document.form.crond_enable[0].checked;
	showhide_div('row_crontabs', v);
	if (!login_safe())
		v = 0;
	textarea_crond_enabled(v);
}

function change_ttyd_enabled(){
	var v = document.form.ttyd_enable[0].checked;
	showhide_div('ttyd_webui', v);
	showhide_div('ttyd_port', v);
}

function on_ttyd_link(){
	var ttyd_url="http";
	var http_url=lan_ipaddr;
	ttyd_url+="://"+http_url+":"+"<% nvram_get_x("","ttyd_port"); %>";
	window_ttyd = window.open(ttyd_url, "ttyd");
	window_ttyd.focus();
}
</script>
<style>
    .caption-bold {
        font-weight: bold;
    }
</style>
</head>

<body onload="initial();" onunLoad="return unload_body();">

<div class="wrapper">
    <div class="container-fluid" style="padding-right: 0px">
        <div class="row-fluid">
            <div class="span3"><center><div id="logo"></div></center></div>
            <div class="span9" >
                <div id="TopBanner"></div>
            </div>
        </div>
    </div>

    <div id="Loading" class="popup_bg"></div>

    <iframe name="hidden_frame" id="hidden_frame" src="" width="0" height="0" frameborder="0"></iframe>
    <form method="post" name="form" id="ruleForm" action="/start_apply.htm" target="hidden_frame">
    <input type="hidden" name="current_page" value="Advanced_Services_Content.asp">
    <input type="hidden" name="next_page" value="">
    <input type="hidden" name="next_host" value="">
    <input type="hidden" name="sid_list" value="LANHostConfig;General;Storage;">
    <input type="hidden" name="group_id" value="">
    <input type="hidden" name="action_mode" value="">
    <input type="hidden" name="action_script" value="">

    <div class="container-fluid">
        <div class="row-fluid">
            <div class="span3">
                <!--Sidebar content-->
                <!--=====Beginning of Main Menu=====-->
                <div class="well sidebar-nav side_nav" style="padding: 0px;">
                    <ul id="mainMenu" class="clearfix"></ul>
                    <ul class="clearfix">
                        <li>
                            <div id="subMenu" class="accordion"></div>
                        </li>
                    </ul>
                </div>
            </div>

            <div class="span9">
                <!--Body content-->
                <div class="row-fluid">
                    <div class="span12">
                        <div class="box well grad_colour_dark_blue">
                            <h2 class="box_head round_top"><#menu5_6#> - <#menu5_6_5#></h2>
                            <div class="round_bottom">
                                <div class="row-fluid">
                                    <div id="tabMenu" class="submenuBlock"></div>
                                    <div class="alert alert-info" style="margin: 10px;"><#Adm_Svc_desc#></div>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table">
                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;"><#Adm_System_webs#></th>
                                        </tr>
                                        <tr id="row_http_proto">
                                            <th><#Adm_System_http_proto#></th>
                                            <td>
                                                <select name="http_proto" class="input" onchange="http_proto_change();">
                                                    <option value="0" <% nvram_match_x("", "http_proto", "0","selected"); %>>HTTP</option>
                                                    <option value="1" <% nvram_match_x("", "http_proto", "1","selected"); %>>HTTPS</option>
                                                    <option value="2" <% nvram_match_x("", "http_proto", "2","selected"); %>>HTTP & HTTPS</option>
                                                </select>
                                            </td>
                                        </tr>
                                        <tr id="row_http_lport">
                                            <th><#Adm_System_http_lport#></th>
                                            <td>
                                                <input type="text" maxlength="5" size="15" name="http_lanport" class="input" value="<% nvram_get_x("", "http_lanport"); %>" onkeypress="return is_number(this,event);"/>
                                                &nbsp;<span style="color:#888;">[80..65535]</span>
                                            </td>
                                        </tr>
                                        <tr id="row_https_lport" style="display:none">
                                            <th><#Adm_System_https_lport#></th>
                                            <td>
                                                <input type="text" maxlength="5" size="15" name="https_lport" class="input" value="<% nvram_get_x("", "https_lport"); %>" onkeypress="return is_number(this,event);"/>
                                                &nbsp;<span style="color:#888;">[81..65535]</span>
                                            </td>
                                        </tr>
                                        <tr id="row_https_clist" style="display:none">
                                            <th><#Adm_System_https_clist#></th>
                                            <td>
                                                <input type="text" maxlength="256" size="15" name="https_clist" class="input" style="width: 286px;" value="<% nvram_get_x("", "https_clist"); %>" onkeypress="return is_string(this,event);"/>
                                            </td>
                                        </tr>
                                        <tr>
                                            <th width="50%"><#Adm_System_http_access#></th>
                                            <td>
                                                <select name="http_access" class="input">
                                                    <option value="0" <% nvram_match_x("", "http_access", "0","selected"); %>><#checkbox_No#> (*)</option>
                                                    <option value="1" <% nvram_match_x("", "http_access", "1","selected"); %>>Wired clients only</option>
                                                    <option value="2" <% nvram_match_x("", "http_access", "2","selected"); %>>Wired and MainAP clients</option>
                                                </select>
                                            </td>
                                        </tr>
                                    </table>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table" id="tbl_https_certs" style="display:none">
                                        <tr>
                                            <th colspan="4" style="background-color: #E3E3E3;"><#Adm_System_https_certs#></th>
                                        </tr>
                                        <tr id="row_https_gen" style="display:none">
                                            <td align="right" style="text-align:right;">
                                                <span class="caption-bold">Server CN:</span>
                                                <input id="https_gen_cn" type="text" maxlength="32" size="10" style="width: 105px;" placeholder="my.domain" onKeyPress="return is_string(this,event);"/>
                                            </td>
                                            <td align="left">
                                                <span class="caption-bold">Bits:</span>
                                                <select id="https_gen_rb" class="input" style="width: 108px;">
                                                    <option value="1024">RSA 1024 (*)</option>
                                                    <option value="2048">RSA 2048</option>
                                                    <option value="4096">RSA 4096</option>
                                                    <option value="prime256v1">EC P-256</option>
                                                    <option value="secp384r1">EC P-384</option>
                                                    <option value="secp521r1">EC P-521</option>
                                                </select>
                                            </td>
                                            <td align="left">
                                                <span class="caption-bold">Days valid:</span>
                                                <input id="https_gen_dv" type="text" maxlength="5" size="10" style="width: 35px;" value="365" onKeyPress="return is_number(this,event);"/>
                                            </td>
                                            <td align="left">
                                                <input id="https_gen_bn" type="button" class="btn" style="width: 145px; outline:0" onclick="create_server_cert();" value="<#VPNS_GenNew#>"/>
                                            </td>
                                        </tr>
                                        <tr>
                                            <td colspan="4" style="padding-bottom: 0px;">
                                                <a href="javascript:spoiler_toggle('ca.crt')"><span>Root CA Certificate (optional)</span></a>
                                                <div id="ca.crt" style="display:none;">
                                                    <textarea rows="8" wrap="off" spellcheck="false" maxlength="8192" class="span12" name="httpssl.ca.crt" style="font-family:'Courier New'; font-size:12px;"><% nvram_dump("httpssl.ca.crt",""); %></textarea>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr>
                                            <td colspan="4" style="padding-bottom: 0px; border-top: 0 none;">
                                                <a href="javascript:spoiler_toggle('dh1024.pem')"><span>Diffie-Hellman PEM (optional)</span></a>
                                                <div id="dh1024.pem" style="display:none;">
                                                    <textarea rows="8" wrap="off" spellcheck="false" maxlength="8192" class="span12" name="httpssl.dh1024.pem" style="font-family:'Courier New'; font-size:12px;"><% nvram_dump("httpssl.dh1024.pem",""); %></textarea>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr>
                                            <td colspan="4" style="padding-bottom: 0px; border-top: 0 none;">
                                                <a href="javascript:spoiler_toggle('server.crt')"><span>Server Certificate (required)</span></a>
                                                <div id="server.crt" style="display:none;">
                                                    <textarea rows="8" wrap="off" spellcheck="false" maxlength="8192" class="span12" name="httpssl.server.crt" style="font-family:'Courier New'; font-size:12px;"><% nvram_dump("httpssl.server.crt",""); %></textarea>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr>
                                            <td colspan="4" style="padding-bottom: 0px; border-top: 0 none;">
                                                <a href="javascript:spoiler_toggle('server.key')"><span>Server Private Key (required)</span></a>
                                                <div id="server.key" style="display:none;">
                                                    <textarea rows="8" wrap="off" spellcheck="false" maxlength="8192" class="span12" name="httpssl.server.key" style="font-family:'Courier New'; font-size:12px;"><% nvram_dump("httpssl.server.key",""); %></textarea>
                                                </div>
                                            </td>
                                        </tr>
                                    </table>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table">
                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;"><#Adm_System_term#></th>
                                        </tr>
                                        <tr>
                                            <th width="50%"><#Adm_System_telnetd#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="telnetd_on_of">
                                                        <input type="checkbox" id="telnetd_fake" <% nvram_match_x("", "telnetd", "1", "value=1 checked"); %><% nvram_match_x("", "telnetd", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="telnetd" id="telnetd_1" class="input" value="1" <% nvram_match_x("", "telnetd", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="telnetd" id="telnetd_0" class="input" value="0" <% nvram_match_x("", "telnetd", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr id="row_sshd">
                                            <th><#Adm_System_sshd#></th>
                                            <td>
                                                <select name="sshd_enable" class="input" onchange="sshd_auth_change();">
                                                    <option value="0" <% nvram_match_x("", "sshd_enable", "0","selected"); %>><#checkbox_No#> (*)</option>
                                                    <option value="1" <% nvram_match_x("", "sshd_enable", "1","selected"); %>><#checkbox_Yes#></option>
                                                    <option value="2" <% nvram_match_x("", "sshd_enable", "2","selected"); %>><#checkbox_Yes#> (authorized_keys only)</option>
                                                </select>
                                            </td>
                                        </tr>
                                        <tr id="row_ssh_keys" style="display:none">
                                            <td colspan="2" style="padding-bottom: 0px;">
                                                <a href="javascript:spoiler_toggle('authorized_keys')"><span><#Adm_System_sshd_keys#> (authorized_keys)</span></a>
                                                <div id="authorized_keys" style="display:none;">
                                                    <textarea rows="8" wrap="off" spellcheck="false" maxlength="8192" class="span12" name="scripts.authorized_keys" style="font-family:'Courier New'; font-size:12px;"><% nvram_dump("scripts.authorized_keys",""); %></textarea>
                                                </div>
                                            </td>
                                        </tr>
                                    </table>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table" id="tbl_wins" style="display:none">
                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;">Windows Internet Name Service (WINS)</th>
                                        </tr>
                                        <tr>
                                            <th width="50%"><#Adm_Svc_wins#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="wins_enable_on_of">
                                                        <input type="checkbox" id="wins_enable_fake" <% nvram_match_x("", "wins_enable", "1", "value=1 checked"); %><% nvram_match_x("", "wins_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="wins_enable" id="wins_enable_1" class="input" value="1" onclick="change_wins_enabled();" <% nvram_match_x("", "wins_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="wins_enable" id="wins_enable_0" class="input" value="0" onclick="change_wins_enabled();" <% nvram_match_x("", "wins_enable", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr id="row_smb_wgrp" style="display:none;">
                                            <th>
                                                <a class="help_tooltip" href="javascript:void(0);" onmouseover="openTooltip(this,17, 3);"><#ShareNode_WorkGroup_itemname#></a>
                                            </th>
                                            <td>
                                                <input type="text" name="st_samba_workgroup" class="input" maxlength="32" size="32" value="<% nvram_get_x("", "st_samba_workgroup"); %>"/>
                                            </td>
                                        </tr>
                                        <tr id="row_smb_lmb" style="display:none;">
                                            <th>
                                                <#StorageLMB#>
                                            </th>
                                            <td>
                                                <select name="st_samba_lmb" class="input">
                                                    <option value="0" <% nvram_match_x("", "st_samba_lmb", "0", "selected"); %>><#checkbox_No#></option>
                                                    <option value="1" <% nvram_match_x("", "st_samba_lmb", "1", "selected"); %>>Local Master Browser (*)</option>
                                                    <option value="2" <% nvram_match_x("", "st_samba_lmb", "2", "selected"); %>>Local & Domain Master Browser</option>
                                                </select>
                                            </td>
                                        </tr>
                                    </table>

                                    <table width="100%" id="tbl_ttyd" cellpadding="4" cellspacing="0" class="table" style="display:none;">
                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;"><#Adm_Svc_ttyd_setup#></th>
                                        </tr>
                                        <tr id="div_ttyd">
                                            <th width="50%"><#Adm_Svc_ttyd_enable#></th>
                                            <td colspan="2">
                                                <div class="main_itoggle">
                                                    <div id="ttyd_enable_on_of">
                                                        <input type="checkbox" id="ttyd_enable_fake" <% nvram_match_x("", "ttyd_enable", "1", "value=1 checked"); %><% nvram_match_x("", "ttyd_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="ttyd_enable" id="ttyd_enable_1" class="input" value="1" onclick="change_ttyd_enabled();" <% nvram_match_x("", "ttyd_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="ttyd_enable" id="ttyd_enable_0" class="input" value="0" onclick="change_ttyd_enabled();" <% nvram_match_x("", "ttyd_enable", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr id="ttyd_port"> <th width="50%"><#Adm_Svc_ttyd_port#></th>
                                            <td>
                                                <input type="text" maxlength="6" class="input" size="15" name="ttyd_port" style="width: 145px" value="<% nvram_get_x("","ttyd_port"); %>" />
                                            </td>
                                        </tr>
                                        <tr id="ttyd_webui">
                                            <td>
                                                <a href="javascript:on_ttyd_link();" id="web_ttyd_link">ttyd Web Shell</a>
                                            </td>
                                        </tr>
                                    </table>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table">
                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;"><#Adm_System_misc#></th>
                                        </tr>
                                        <tr id="services_nav_row">
                                            <th><#Adm_Svc_section_nav#></th>
                                            <td>
                                                <a href="#smartdns_section_row">SmartDNS</a> &nbsp;|&nbsp;
                                                <a href="#porkbun_section_row">Porkbun DDNS</a> &nbsp;|&nbsp;
                                                <a href="#wireguard_section_row">WireGuard</a> &nbsp;|&nbsp;
                                                <a href="#other_section_row"><#Adm_Svc_section_other#></a>
                                            </td>
                                        </tr>
										
                                        <tr id="div_vlmcsd">
                                            <th><#Adm_Svc_vlmcsd#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="vlmcsd_enable_on_of">
                                                        <input type="checkbox" id="vlmcsd_enable_fake" <% nvram_match_x("", "vlmcsd_enable", "1", "value=1 checked"); %><% nvram_match_x("", "vlmcsd_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="vlmcsd_enable" id="vlmcsd_enable_1" class="input" value="1" <% nvram_match_x("", "vlmcsd_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="vlmcsd_enable" id="vlmcsd_enable_0" class="input" value="0" <% nvram_match_x("", "vlmcsd_enable", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>

                                        <tr id="smartdns_section_row">
                                            <th colspan="2" style="background-color: #EAF2FB; border-left: 4px solid #4A90E2; padding: 8px 12px;">
                                                <#Adm_Svc_section_smartdns#>
                                                <div style="color:#666; font-weight:normal; font-size:12px; margin-top:2px;"><#Adm_Svc_section_smartdns_desc#></div>
                                            </th>
                                        </tr>
                                        <tr id="div_smartdns">
                                            <th><#Adm_Svc_smartdns#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="smartdns_enable_on_of">
                                                        <input type="checkbox" id="smartdns_enable_fake" <% nvram_match_x("", "smartdns_enable", "1", "value=1 checked"); %><% nvram_match_x("", "smartdns_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="smartdns_enable" id="smartdns_enable_1" class="input" value="1" <% nvram_match_x("", "smartdns_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="smartdns_enable" id="smartdns_enable_0" class="input" value="0" <% nvram_match_x("", "smartdns_enable", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr id="smartdns_port_row">
                                            <th><#Adm_Svc_smartdns_port#></th>
                                            <td><input type="text" maxlength="5" class="input" size="15" name="smartdns_port" style="width: 145px" value="<% nvram_get_x("","smartdns_port"); %>" /></td>
                                        </tr>
                                        <tr id="smartdns_upstream_row">
                                            <th><#Adm_Svc_smartdns_upstream#></th>
                                            <td><input type="text" maxlength="200" class="input" size="40" name="smartdns_upstream" style="width: 300px" value="<% nvram_get_x("","smartdns_upstream"); %>" /></td>
                                        </tr>
                                        <tr id="smartdns_tls_row">
                                            <th><#Adm_Svc_smartdns_tls#></th>
                                            <td>
                                                <select name="smartdns_tls_mode" class="input">
                                                    <option value="0" <% nvram_match_x("", "smartdns_tls_mode", "0", "selected"); %>><#Adm_Svc_smartdns_tls_off#></option>
                                                    <option value="1" <% nvram_match_x("", "smartdns_tls_mode", "1", "selected"); %>><#Adm_Svc_smartdns_tls_ali_doh#></option>
                                                    <option value="2" <% nvram_match_x("", "smartdns_tls_mode", "2", "selected"); %>><#Adm_Svc_smartdns_tls_ali_dot#></option>
                                                    <option value="3" <% nvram_match_x("", "smartdns_tls_mode", "3", "selected"); %>><#Adm_Svc_smartdns_tls_tencent_doh#></option>
                                                    <option value="4" <% nvram_match_x("", "smartdns_tls_mode", "4", "selected"); %>><#Adm_Svc_smartdns_tls_tencent_dot#></option>
                                                </select>
                                                <div style="color:#888; margin-top:4px;"><#Adm_Svc_smartdns_tls_hint#></div>
                                            </td>
                                        </tr>
                                        <tr id="smartdns_cache_row">
                                            <th><#Adm_Svc_smartdns_cache#></th>
                                            <td><input type="text" maxlength="6" class="input" size="15" name="smartdns_cache" style="width: 145px" value="<% nvram_get_x("","smartdns_cache"); %>" /></td>
                                        </tr>

                                        <tr id="porkbun_section_row">
                                            <th colspan="2" style="background-color: #EAF2FB; border-left: 4px solid #4A90E2; padding: 8px 12px;">
                                                <#Adm_Svc_section_porkbun#>
                                                <div style="color:#666; font-weight:normal; font-size:12px; margin-top:2px;"><#Adm_Svc_section_porkbun_desc#></div>
                                            </th>
                                        </tr>
                                        <tr id="div_porkbun">
                                            <th><#Adm_Svc_porkbun#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="porkbun_enable_on_of">
                                                        <input type="checkbox" id="porkbun_enable_fake" <% nvram_match_x("", "porkbun_enable", "1", "value=1 checked"); %><% nvram_match_x("", "porkbun_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="porkbun_enable" id="porkbun_enable_1" class="input" value="1" <% nvram_match_x("", "porkbun_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="porkbun_enable" id="porkbun_enable_0" class="input" value="0" <% nvram_match_x("", "porkbun_enable", "0", "checked"); %>/><#checkbox_No#>
                                                    <input type="hidden" name="porkbun_has_key" value="<% nvram_get_x("","porkbun_has_key"); %>" />
                                                </div>
                                            </td>
                                        </tr>
                                        <tr id="porkbun_key_status_row">
                                            <th><#Adm_Svc_porkbun_key_status#></th>
                                            <td>
                                                <span id="porkbun_key_saved" style="display:none"><#Adm_Svc_porkbun_key_saved#></span>
                                                <span id="porkbun_key_empty" style="display:none"><#Adm_Svc_porkbun_key_empty#></span>
                                            </td>
                                        </tr>
                                        <tr id="porkbun_apikey_row">
                                            <th><#Adm_Svc_porkbun_apikey#></th>
                                            <td><input type="password" maxlength="120" class="input" size="50" name="porkbun_apikey_new" style="width: 380px" value="" placeholder="<#Adm_Svc_porkbun_leave_blank#>" /></td>
                                        </tr>
                                        <tr id="porkbun_secret_row">
                                            <th><#Adm_Svc_porkbun_secret#></th>
                                            <td><input type="password" maxlength="120" class="input" size="50" name="porkbun_secret_new" style="width: 380px" value="" placeholder="<#Adm_Svc_porkbun_leave_blank#>" /></td>
                                        </tr>
                                        <tr id="porkbun_domain_row">
                                            <th><#Adm_Svc_porkbun_domain#></th>
                                            <td><input type="text" maxlength="120" class="input" size="40" name="porkbun_domain" style="width: 300px" value="<% nvram_get_x("","porkbun_domain"); %>" /></td>
                                        </tr>
                                        <tr id="porkbun_hosts_row">
                                            <th><#Adm_Svc_porkbun_hosts#></th>
                                            <td><input type="text" maxlength="200" class="input" size="50" name="porkbun_hosts" style="width: 380px" value="<% nvram_get_x("","porkbun_hosts"); %>" /></td>
                                        </tr>
                                        <tr id="porkbun_type_row">
                                            <th><#Adm_Svc_porkbun_types#></th>
                                            <td>
                                                <select name="porkbun_types" class="input">
                                                    <option value="AAAA" <% nvram_match_x("", "porkbun_types", "AAAA", "selected"); %>>仅 AAAA (IPv6)</option>
                                                    <option value="A" <% nvram_match_x("", "porkbun_types", "A", "selected"); %>>仅 A (IPv4)</option>
                                                    <option value="A,AAAA" <% nvram_match_x("", "porkbun_types", "A,AAAA", "selected"); %>>A + AAAA</option>
                                                </select>
                                            </td>
                                        </tr>
                                        <tr id="porkbun_interval_row">
                                            <th><#Adm_Svc_porkbun_interval#></th>
                                            <td><input type="text" maxlength="4" class="input" size="15" name="porkbun_interval" style="width: 145px" value="<% nvram_get_x("","porkbun_interval"); %>" /></td>
                                        </tr>
                                        <tr id="porkbun_hint_row">
                                            <th></th>
                                            <td><div style="color:#888;"><#Adm_Svc_porkbun_hint#></div></td>
                                        </tr>

                                        <tr id="wireguard_section_row">
                                            <th colspan="2" style="background-color: #EAF2FB; border-left: 4px solid #4A90E2; padding: 8px 12px;">
                                                <#Adm_Svc_section_wireguard#>
                                                <div style="color:#666; font-weight:normal; font-size:12px; margin-top:2px;"><#Adm_Svc_section_wireguard_desc#></div>
                                            </th>
                                        </tr>
                                        <tr id="div_wireguard">
                                            <th><#Adm_Svc_wireguard#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="wireguard_enable_on_of">
                                                        <input type="checkbox" id="wireguard_enable_fake" <% nvram_match_x("", "wireguard_enable", "1", "value=1 checked"); %><% nvram_match_x("", "wireguard_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="wireguard_enable" id="wireguard_enable_1" class="input" value="1" <% nvram_match_x("", "wireguard_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="wireguard_enable" id="wireguard_enable_0" class="input" value="0" <% nvram_match_x("", "wireguard_enable", "0", "checked"); %>/><#checkbox_No#>
                                                    <input type="hidden" name="wireguard_has_key" value="<% nvram_get_x("","wireguard_has_key"); %>" />
                                                </div>
                                            </td>
                                        </tr>
                                        <tr id="wireguard_key_status_row">
                                            <th><#Adm_Svc_wireguard_key_status#></th>
                                            <td>
                                                <span id="wireguard_key_saved" style="display:none"><#Adm_Svc_wireguard_key_saved#></span>
                                                <span id="wireguard_key_empty" style="display:none"><#Adm_Svc_wireguard_key_empty#></span>
                                            </td>
                                        </tr>
                                        <tr id="wireguard_private_key_row">
                                            <th><#Adm_Svc_wireguard_private_key#></th>
                                            <td><input type="password" maxlength="64" class="input" size="50" name="wireguard_private_key_new" style="width: 380px" value="" placeholder="<#Adm_Svc_wireguard_leave_blank#>" /></td>
                                        </tr>
                                        <tr id="wireguard_server_pubkey_row">
                                            <th><#Adm_Svc_wireguard_server_pubkey#></th>
                                            <td><input type="text" maxlength="64" class="input" size="50" name="wireguard_server_pubkey" style="width: 380px" value="<% nvram_get_x("","wireguard_server_pubkey"); %>" readonly /></td>
                                        </tr>
                                        <tr id="wireguard_port_row">
                                            <th><#Adm_Svc_wireguard_port#></th>
                                            <td><input type="text" maxlength="5" class="input" size="15" name="wireguard_port" style="width: 145px" value="<% nvram_get_x("","wireguard_port"); %>" /></td>
                                        </tr>
                                        <tr id="wireguard_address_row">
                                            <th><#Adm_Svc_wireguard_address#></th>
                                            <td><input type="text" maxlength="32" class="input" size="25" name="wireguard_address" style="width: 220px" value="<% nvram_get_x("","wireguard_address"); %>" /></td>
                                        </tr>
                                        <tr id="wireguard_nat_row">
                                            <th><#Adm_Svc_wireguard_lan_nat#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="wireguard_lan_nat_on_of">
                                                        <input type="checkbox" id="wireguard_lan_nat_fake" <% nvram_match_x("", "wireguard_lan_nat", "1", "value=1 checked"); %><% nvram_match_x("", "wireguard_lan_nat", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="wireguard_lan_nat" id="wireguard_lan_nat_1" class="input" value="1" <% nvram_match_x("", "wireguard_lan_nat", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="wireguard_lan_nat" id="wireguard_lan_nat_0" class="input" value="0" <% nvram_match_x("", "wireguard_lan_nat", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr id="wireguard_webui_row">
                                            <th><#Adm_Svc_wireguard_webui#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="wireguard_webui_on_of">
                                                        <input type="checkbox" id="wireguard_webui_fake" <% nvram_match_x("", "wireguard_webui", "1", "value=1 checked"); %><% nvram_match_x("", "wireguard_webui", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="wireguard_webui" id="wireguard_webui_1" class="input" value="1" <% nvram_match_x("", "wireguard_webui", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="wireguard_webui" id="wireguard_webui_0" class="input" value="0" <% nvram_match_x("", "wireguard_webui", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                                <div style="color:#888; margin-top:4px;"><#Adm_Svc_wireguard_webui_hint#></div>
                                            </td>
                                        </tr>
                                        <tr id="wireguard_client_section_row">
                                            <th colspan="2" style="background-color: #E3E3E3;"><#Adm_Svc_wireguard_client_section#></th>
                                        </tr>
                                        <tr id="wireguard_peer_allowed_row">
                                            <th><#Adm_Svc_wireguard_client_address#></th>
                                            <td><input type="text" maxlength="32" class="input" size="25" name="wireguard_peer_allowed_ips" style="width: 220px" value="<% nvram_get_x("","wireguard_peer_allowed_ips"); %>" /></td>
                                        </tr>
                                        <tr id="wireguard_client_allowed_row">
                                            <th><#Adm_Svc_wireguard_client_allowed#></th>
                                            <td><input type="text" maxlength="200" class="input" size="50" name="wireguard_client_allowed_ips" style="width: 380px" value="<% nvram_get_x("","wireguard_client_allowed_ips"); %>" /></td>
                                        </tr>
                                        <tr id="wireguard_endpoint_row">
                                            <th><#Adm_Svc_wireguard_endpoint#></th>
                                            <td><input type="text" maxlength="120" class="input" size="30" name="wireguard_endpoint" style="width: 260px" value="<% nvram_get_x("","wireguard_endpoint"); %>" placeholder="vpn.example.com" /></td>
                                        </tr>
                                        <tr id="wireguard_client_dns_row">
                                            <th><#Adm_Svc_wireguard_dns#></th>
                                            <td><input type="text" maxlength="120" class="input" size="30" name="wireguard_client_dns" style="width: 260px" value="<% nvram_get_x("","wireguard_client_dns"); %>" placeholder="192.168.2.1" /></td>
                                        </tr>
                                        <tr id="wireguard_client_status_row">
                                            <th><#Adm_Svc_wireguard_client_status#></th>
                                            <td>
                                                <span id="wireguard_client_saved" style="display:none"><#Adm_Svc_wireguard_client_saved#></span>
                                                <span id="wireguard_client_empty" style="display:none"><#Adm_Svc_wireguard_client_empty#></span>
                                            </td>
                                        </tr>
                                        <tr id="wireguard_generate_row">
                                            <th></th>
                                            <td><input type="button" id="wireguard_gen_btn" class="btn" style="width: 210px; outline:0" onclick="generate_wireguard_client();" value="<#Adm_Svc_wireguard_generate#>" /></td>
                                        </tr>
                                        <tr id="wireguard_peer_key_row">
                                            <th><#Adm_Svc_wireguard_manual_key#></th>
                                            <td><input type="text" maxlength="64" class="input" size="50" name="wireguard_peer_public_key" style="width: 380px" value="<% nvram_get_x("","wireguard_peer_public_key"); %>" /></td>
                                        </tr>
                                        <tr id="wireguard_hint_row">
                                            <th></th>
                                            <td><div style="color:#888;"><#Adm_Svc_wireguard_hint#></div></td>
                                        </tr>

                                        <tr id="other_section_row">
                                            <th colspan="2" style="background-color: #EAF2FB; border-left: 4px solid #4A90E2; padding: 8px 12px;">
                                                <#Adm_Svc_section_other#>
                                                <div style="color:#666; font-weight:normal; font-size:12px; margin-top:2px;"><#Adm_Svc_section_other_desc#></div>
                                            </th>
                                        </tr>
                                        <tr id="div_napt66">
                                            <th><#Adm_Svc_napt66#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="napt66_enable_on_of">
                                                        <input type="checkbox" id="napt66_enable_fake" <% nvram_match_x("", "napt66_enable", "1", "value=1 checked"); %><% nvram_match_x("", "napt66_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="napt66_enable" id="napt66_enable_1" class="input" value="1" <% nvram_match_x("", "napt66_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="napt66_enable" id="napt66_enable_0" class="input" value="0" <% nvram_match_x("", "napt66_enable", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th><#Adm_Svc_lltd#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="lltd_enable_on_of">
                                                        <input type="checkbox" id="lltd_enable_fake" <% nvram_match_x("", "lltd_enable", "1", "value=1 checked"); %><% nvram_match_x("", "lltd_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="lltd_enable" id="lltd_enable_1" class="input" value="1" <% nvram_match_x("", "lltd_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="lltd_enable" id="lltd_enable_0" class="input" value="0" <% nvram_match_x("", "lltd_enable", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr>
                                            <th><#Adm_Svc_adsc#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="adsc_enable_on_of">
                                                        <input type="checkbox" id="adsc_enable_fake" <% nvram_match_x("", "adsc_enable", "1", "value=1 checked"); %><% nvram_match_x("", "adsc_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="adsc_enable" id="adsc_enable_1" class="input" value="1" <% nvram_match_x("", "adsc_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="adsc_enable" id="adsc_enable_0" class="input" value="0" <% nvram_match_x("", "adsc_enable", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr>
                                            <th><#Adm_Svc_crond#></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="crond_enable_on_of">
                                                        <input type="checkbox" id="crond_enable_fake" <% nvram_match_x("", "crond_enable", "1", "value=1 checked"); %><% nvram_match_x("", "crond_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="crond_enable" id="crond_enable_1" class="input" value="1" <% nvram_match_x("", "crond_enable", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="crond_enable" id="crond_enable_0" class="input" value="0" <% nvram_match_x("", "crond_enable", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr id="row_crontabs" style="display:none">
                                            <td colspan="2">
                                                <a href="javascript:spoiler_toggle('crond_crontabs')"><span><#Adm_Svc_crontabs#></span></a>
                                                <div id="crond_crontabs" style="display:none;">
                                                    <textarea rows="8" wrap="off" spellcheck="false" maxlength="8192" class="span12" name="crontab.login" style="font-family:'Courier New'; font-size:12px;"><% nvram_dump("crontab.login",""); %></textarea>
                                                </div>
                                            </td>
                                        </tr>
                                        <tr>
                                            <th width="50%"><a class="help_tooltip" href="javascript:void(0);" onmouseover="openTooltip(this,23,1);"><#TweaksWdg#></a></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="watchdog_cpu_on_of">
                                                        <input type="checkbox" id="watchdog_cpu_fake" <% nvram_match_x("", "watchdog_cpu", "1", "value=1 checked"); %><% nvram_match_x("", "watchdog_cpu", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" name="watchdog_cpu" id="watchdog_cpu_1" class="input" value="1" <% nvram_match_x("", "watchdog_cpu", "1", "checked"); %>/><#checkbox_Yes#>
                                                    <input type="radio" name="watchdog_cpu" id="watchdog_cpu_0" class="input" value="0" <% nvram_match_x("", "watchdog_cpu", "0", "checked"); %>/><#checkbox_No#>
                                                </div>
                                            </td>
                                        </tr>
                                    </table>

                                    <table class="table">
                                        <tr>
                                            <td style="border: 0 none;">
                                                <center><input class="btn btn-primary" style="width: 219px" onclick="applyRule();" type="button" value="<#CTL_apply#>" /></center>
                                            </td>
                                        </tr>
                                    </table>
                                </div>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>

    </form>

    <div id="footer"></div>
</div>
</body>
</html>
