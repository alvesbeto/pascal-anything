unit umain;

{$mode objfpc}{$H+}

interface

{ Printable reports: vendor fortesreport-ce (frce), copy templates/lazarus/fortes_report_helper.pas — docs/fortesreport-ce-reference.md }

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ComCtrls,
  Menus, ActnList, ExtCtrls;

type
  TMainForm = class(TForm)
    ActionList1: TActionList;
    actStart: TAction;
    actStop: TAction;
    actPause: TAction;
    actRemove: TAction;
    actCopyLink: TAction;
    MainMenu1: TMainMenu;
    miTask: TMenuItem;
    miStart: TMenuItem;
    miStop: TMenuItem;
    ToolBar1: TToolBar;
    btnStart: TToolButton;
    btnStop: TToolButton;
    ListView1: TListView;
    PopupMenu1: TPopupMenu;
    pmStart: TMenuItem;
    pmRemove: TMenuItem;
    StatusBar1: TStatusBar;
    RefreshTimer: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure actStartExecute(Sender: TObject);
    procedure RefreshTimerTimer(Sender: TObject);
    procedure UpdateActions(Sender: TObject);
  private
    FTaskRunning: Boolean;
  public
  end;

var
  MainForm: TMainForm;

implementation

{$R *.lfm}

procedure TMainForm.FormCreate(Sender: TObject);
begin
  FTaskRunning := False;
  Menu := MainMenu1;
  ListView1.PopupMenu := PopupMenu1;
  RefreshTimer.Interval := 500;
  RefreshTimer.Enabled := True;
end;

procedure TMainForm.FormShow(Sender: TObject);
begin
  UpdateActions(Self);
end;

procedure TMainForm.actStartExecute(Sender: TObject);
begin
  FTaskRunning := True;
  UpdateActions(Self);
end;

procedure TMainForm.RefreshTimerTimer(Sender: TObject);
begin
  UpdateActions(Sender);
end;

procedure TMainForm.UpdateActions(Sender: TObject);
begin
  actStart.Enabled := not FTaskRunning;
  actStop.Enabled := FTaskRunning;
  actPause.Enabled := FTaskRunning;
  actRemove.Enabled := ListView1.Selected <> nil;
  actCopyLink.Enabled := ListView1.Selected <> nil;
end;

end.