module Certificates
  module IBelong
    class AutoEnrolmentsController < ApplicationController
      include ConfirmsUnenrolment

      private

      def unenrol_programme
        Programme.i_belong
      end
    end
  end
end
