% Connect_OPCUA_Read: configura os blocos OPC UA Read do modelo (variaveis REAIS; so o TWIN tem Read).
% Para cada Read: Read -> BUS_xx (Bus Selector) -> MATLAB Function (u1..uN = nomes das variaveis).
% Acha no servidor (None/None) o no "Value" de cada nome e refaz o NodeList (ordem u1..uN) e o
% OutputSignals do BUS_xx (Value_<id>). Se um nome nao existir no servidor, mantem o ID antigo (com aviso).
%   Write: Connect_OPCUA_Write.m   |   os dois: Connect_OPCUA_ReadWrite.m
% Modelo alvo (antes de rodar):
%   modelo_alvo = "FullFMS_TWIN_V0_1_7_R2025b";
if exist('modelo_alvo','var'), model_name = string(modelo_alvo); else, model_name = "FullFMS_SIM_V0_1_9_R2025b"; end
opcPort = 53880;
ipMapR = containers.Map({'MASTER','NODE','HD1','SORT','TEST','DIST','HD2','PROC'}, ...
    {'200.145.26.202','200.145.26.213','200.145.26.203','200.145.26.204','200.145.26.205','200.145.26.206','200.145.26.207','200.145.26.208'});
mdlAlvo = model_name; load_system(mdlAlvo); model_name = mdlAlvo;   % o PreLoadFcn carrega o BUS_CONFIG.mat, que tem um model_name antigo
%==========================================================================
blkR = find_system(model_name, 'SearchDepth', 1, 'MaskType', 'opcUARead');
for r = 1:numel(blkR)
    try
        % IP da estacao pelo nome do bloco (OPC UA Read-<EST>); se o nome nao estiver no mapa, tenta o servidor do bloco
        est = erase(get_param(blkR{r},'Name'), 'OPC UA Read-');
        if isKey(ipMapR, est), ipR = ipMapR(est);
        else, ipR = regexp(get_param(blkR{r},'SelectedServer'), '\d+\.\d+\.\d+\.\d+', 'match', 'once'); end
        if isempty(ipR), error('IP do servidor nao encontrado para o bloco %s', get_param(blkR{r},'Name')); end
        lhR = get_param(blkR{r},'LineHandles'); selR = get_param(lhR.Outport(1),'DstBlockHandle');
        lhS = get_param(selR,'LineHandles');   mfR  = get_param(lhS.Outport(1),'DstBlockHandle');
        cfg = find(sfroot,'-isa','Stateflow.EMChart','Path',getfullname(mfR));
        tok = regexp(cfg.Script, '(\<[A-Z]_\d{2,3}_\w+)\s*=\s*[^;\n]*?\<u(\d+)\>[^;\n]*;', 'tokens');   % aceita u3, logical(double(u3(1))), double(u3(1)); estacoes de 2 e 3 digitos
        nmR = strings(1, numel(tok));
        for k = 1:numel(tok), nmR(str2double(tok{k}{2})) = tok{k}{1}; end
        old = eval(get_param(blkR{r},'NodeList'));
        try, u = opcua(ipR, opcPort, 'UseDiscoveryHostname', true);
        catch, u = opcua(ipR, opcPort);   % servidor sem hostname na descoberta ("Client Host is empty"): usa o IP
        end
        setSecurityModel(u, 'None', 'None');
        connect(u);
        raiz = u.Namespace([u.Namespace.NamespaceIndex] ~= 0);
        ws = warning('off', 'all');
        n1 = findNodeByName(raiz, char(nmR(1)), '-once');
        topo = n1.Parent.Parent;  mpR = containers.Map;
        P = topo.Children;
        for f = 1:numel(P)
            V = P(f).Children;
            for v = 1:numel(V)
                C = V(v).Children;
                if isempty(C), continue; end
                c = C(strcmp({C.Name},'Value'));
                if ~isempty(c), mpR(V(v).Name) = [double(c(1).NamespaceIndex) double(c(1).Identifier)]; end
            end
        end
        warning(ws); disconnect(u);
        rows = strings(1, numel(nmR)); sels = strings(1, numel(nmR)); falt = strings(0);
        for k = 1:numel(nmR)
            if isKey(mpR, char(nmR(k))), nid = mpR(char(nmR(k)));
            else, nid = [str2double(old{k,3}) str2double(old{k,4})]; falt(end+1) = nmR(k); end %#ok<SAGROW>
            rows(k) = sprintf("'%d','Value','%d','%d','1'", k, nid(1), nid(2));
            sels(k) = "Value_" + nid(2);
        end
        set_param(blkR{r}, 'NodeList', "{ " + strjoin(rows, "; ") + " }");
        set_param(selR, 'OutputSignals', strjoin(sels, ','));
        fprintf('Read [%s] %s: %d nos pelo nome no servidor\n', get_param(blkR{r},'Name'), ipR, numel(nmR) - numel(falt));
        if ~isempty(falt), fprintf('ATENCAO: nao achados no servidor (ID antigo mantido): %s\n', strjoin(falt, ', ')); end
    catch ME
        fprintf('ATENCAO [%s]: Read nao reconfigurado (%s)\n', get_param(blkR{r},'Name'), ME.message);
    end
end
if isempty(blkR), fprintf('Nenhum bloco OPC UA Read em %s (o SIM nao le do servidor)\n', model_name); end
%==========================================================================
% modelo_alvo volta ao padrao (SIM) na proxima execucao; o ReadWrite limpa no fim
if ~exist('connect_rw','var'), clear modelo_alvo; end
