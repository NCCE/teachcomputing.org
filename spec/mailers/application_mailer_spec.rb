require "rails_helper"

class TestMailer < ApplicationMailer
  def test_email(user:, record_sent: false)
    mail(to: user, subject: "Test Email", record_sent_mail: record_sent, mailer_type: "test",
      body: "Test")
  end

  def test_email_to_address(user:)
    @user = user
    mail(to: user.email, subject: "Test Email", body: "Test")
  end
end

RSpec.describe ApplicationMailer do
  let!(:user) { create(:user, email: "test@example.com") }

  describe ".mail" do
    context "when the user is anonymised" do
      before { user.anonymise!(reason: :admin_deleted) }

      it "does not send an email" do
        expect { TestMailer.test_email(record_sent: true, user:).deliver_now }
          .not_to change { ActionMailer::Base.deliveries.count }
      end

      it "does not record email being sent" do
        expect { TestMailer.test_email(record_sent: true, user:).deliver_now }
          .not_to change(SentEmail, :count)
      end

      it "does not send when to: is an address and @user is set" do
        expect { TestMailer.test_email_to_address(user:).deliver_now }
          .not_to change { ActionMailer::Base.deliveries.count }
      end
    end

    context "when to: is an address and @user is set" do
      it "sends an email to a user who isn't anonymised" do
        expect { TestMailer.test_email_to_address(user:).deliver_now }
          .to change { ActionMailer::Base.deliveries.count }.by(1)
      end
    end

    context "when record_sent_email is false" do
      it "does not record email being sent" do
        expect { TestMailer.test_email(user:).deliver_now }
          .not_to change(SentEmail, :count)
      end

      it "queus email to be sent" do
        expect { TestMailer.test_email(user:).deliver_now }
          .to change { ActionMailer::Base.deliveries.count }.by(1)
      end
    end

    context "when record_sent_email is true" do
      it "records email being sent" do
        expect { TestMailer.test_email(record_sent: true, user:).deliver_now }
          .to change(SentEmail, :count).by(1)
      end

      it "queus email to be sent" do
        expect { TestMailer.test_email(record_sent: true, user:).deliver_now }
          .to change { ActionMailer::Base.deliveries.count }.by(1)
      end

      context "when recording email errors" do
        before do
          create(:sent_email, mailer_type: "test", subject: "Test Email", user: user)
          allow(Sentry).to receive(:capture_message)
        end

        it "does not raise error" do
          expect { TestMailer.test_email(record_sent: true, user:).deliver_now }
            .not_to raise_error
        end

        it "logs error to sentry" do
          TestMailer.test_email(record_sent: true, user:).deliver_now
          expect(Sentry)
            .to have_received(:capture_message)
            .with("Error recording email sending: Validation failed: User has already been taken")
        end

        it "does not queue email" do
          expect { TestMailer.test_email(record_sent: true, user:).deliver_now }
            .to change { ActionMailer::Base.deliveries.count }.by(0)
        end
      end
    end
  end
end
